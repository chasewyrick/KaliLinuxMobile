#!/usr/bin/env python3
"""End-to-end smoke test for the Kali Mobile Bridge.

Usage:
    python3 bridge/smoke_test.py

Starts a temporary bridge on 127.0.0.1, exercises every HTTP endpoint, opens
a terminal over WebSocket, runs commands and checks authentication failures.
Exit code 0 means everything passed.
"""

from __future__ import annotations

import asyncio
import json
import os
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import aiohttp

BRIDGE = Path(__file__).with_name("kali_bridge.py")


def free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        sock.bind(("127.0.0.1", 0))
        return int(sock.getsockname()[1])


async def wait_ready(session: aiohttp.ClientSession, base: str, timeout: float = 15.0) -> None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        try:
            async with session.get(base + "/", timeout=aiohttp.ClientTimeout(total=1)) as resp:
                if resp.status == 200:
                    return
        except Exception:
            pass
        await asyncio.sleep(0.2)
    raise AssertionError("bridge did not start in time")


async def main() -> int:
    port = free_port()
    base = f"http://127.0.0.1:{port}"

    with tempfile.TemporaryDirectory() as temp_dir:
        token_file = Path(temp_dir) / "token"
        env = os.environ.copy()
        env.pop("KALI_MOBILE_TOKEN", None)
        env["PYTHONIOENCODING"] = "utf-8"
        process = subprocess.Popen(
            [
                sys.executable,
                str(BRIDGE),
                "--host",
                "127.0.0.1",
                "--port",
                str(port),
                "--token-file",
                str(token_file),
            ],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            env=env,
            text=True,
        )
        try:
            async with aiohttp.ClientSession() as session:
                await wait_ready(session, base)

                assert token_file.exists(), "bridge should create the token file"
                generated_token = token_file.read_text(encoding="utf-8").strip()
                assert len(generated_token) >= 32, "bridge should generate a strong token"
                headers = {"Authorization": f"Bearer {generated_token}"}

                # --- auth checks -------------------------------------------------
                async with session.get(base + "/api/v1/health") as resp:
                    assert resp.status == 401, f"health without token: {resp.status}"
                async with session.get(
                    base + "/api/v1/health", headers={"Authorization": "Bearer wrong"}
                ) as resp:
                    assert resp.status == 401, f"health with wrong token: {resp.status}"
                async with session.get(base + "/api/v1/health", headers=headers) as resp:
                    assert resp.status == 200
                    health = await resp.json()
                    assert health["service"] == "kali-mobile-bridge"
                    assert health["status"] == "ok"

                # --- status ------------------------------------------------------
                async with session.get(base + "/api/v1/status", headers=headers) as resp:
                    assert resp.status == 200
                    status = await resp.json()
                    for key in ("hostname", "os", "kernel", "user", "home", "shell", "is_kali"):
                        assert key in status, f"status missing {key}"
                    assert status["home"]

                # --- tool availability ------------------------------------------
                payload = {
                    "binaries": [
                        sys.executable and Path(sys.executable).stem,
                        "definitely-not-a-real-binary-xyz",
                        "../etc/passwd",
                    ]
                }
                async with session.post(
                    base + "/api/v1/tools/check", headers=headers, json=payload
                ) as resp:
                    assert resp.status == 200
                    tools = (await resp.json())["tools"]
                    assert tools["definitely-not-a-real-binary-xyz"]["installed"] is False
                    assert tools["../etc/passwd"]["installed"] is False
                    assert tools[Path(sys.executable).stem]["installed"] is True

                # --- one-shot command -------------------------------------------
                async with session.post(
                    base + "/api/v1/run",
                    headers=headers,
                    json={"command": "echo hello-kali", "timeout_seconds": 5},
                ) as resp:
                    assert resp.status == 200
                    result = await resp.json()
                    assert "hello-kali" in result["stdout"], result
                    assert result["exit_code"] == 0, result
                    assert result["timed_out"] is False

                timeout_command = (
                    f'"{sys.executable}" -c "import time; time.sleep(10)"'
                    if os.name == "nt"
                    else f"{sys.executable} -c 'import time; time.sleep(10)'"
                )
                started = time.monotonic()
                async with session.post(
                    base + "/api/v1/run",
                    headers=headers,
                    json={"command": timeout_command, "timeout_seconds": 1},
                ) as resp:
                    body = await resp.text()
                    assert resp.status == 200, f"{resp.status}: {body[:500]}"
                    result = json.loads(body)
                    assert result["timed_out"] is True, result
                    assert time.monotonic() - started < 8

                async with session.post(
                    base + "/api/v1/run", headers=headers, json={"command": ""}
                ) as resp:
                    assert resp.status == 400

                # --- terminal ticket auth ---------------------------------------
                async with session.post(base + "/api/v1/terminal/ticket") as resp:
                    assert resp.status == 401
                async with session.post(
                    base + "/api/v1/terminal/ticket", headers=headers
                ) as resp:
                    assert resp.status == 200
                    ticket_data = await resp.json()
                    ticket = ticket_data["ticket"]
                    assert ticket_data["expires_in"] == 60

                ws_url = base.replace("http://", "ws://") + "/ws/terminal"
                async with session.ws_connect(ws_url, params={"ticket": ticket}) as ws:
                    first = await asyncio.wait_for(ws.receive(), timeout=5)
                    ready = json.loads(first.data)
                    assert ready["type"] == "ready", ready

                    await ws.send_json({"type": "resize", "cols": 100, "rows": 30})
                    await ws.send_json({"type": "ping"})
                    newline = "\r\n" if os.name == "nt" else "\r"
                    await ws.send_json({"type": "input", "data": "echo ws-kali-ok" + newline})

                    output = ""
                    deadline = time.monotonic() + 8
                    while "ws-kali-ok" not in output and time.monotonic() < deadline:
                        message = await asyncio.wait_for(ws.receive(), timeout=3)
                        if message.type == aiohttp.WSMsgType.BINARY:
                            output += message.data.decode("utf-8", errors="replace")
                        elif message.type == aiohttp.WSMsgType.TEXT:
                            event = json.loads(message.data)
                            if event.get("type") == "pong":
                                continue
                        elif message.type in (
                            aiohttp.WSMsgType.CLOSE,
                            aiohttp.WSMsgType.CLOSED,
                            aiohttp.WSMsgType.ERROR,
                        ):
                            break
                    assert "ws-kali-ok" in output, f"terminal output was: {output!r}"

                    await ws.send_json({"type": "input", "data": "exit" + newline})
                    exit_event = None
                    deadline = time.monotonic() + 5
                    while time.monotonic() < deadline:
                        try:
                            message = await asyncio.wait_for(ws.receive(), timeout=1)
                        except asyncio.TimeoutError:
                            continue
                        if message.type == aiohttp.WSMsgType.TEXT:
                            event = json.loads(message.data)
                            if event.get("type") == "exit":
                                exit_event = event
                                break
                        elif message.type in (
                            aiohttp.WSMsgType.CLOSE,
                            aiohttp.WSMsgType.CLOSED,
                        ):
                            break
                    assert exit_event is not None, "terminal should report exit event"

                # Ticket must be single-use.
                try:
                    async with session.ws_connect(ws_url, params={"ticket": ticket}) as ws:
                        raise AssertionError("reused ticket should not connect")
                except aiohttp.WSServerHandshakeError as exc:
                    assert exc.status == 401

            print("PASS: auth, health, status, tools, run, timeout, ticket, terminal, exit")
            return 0
        finally:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait(timeout=5)


if __name__ == "__main__":
    try:
        raise SystemExit(asyncio.run(main()))
    except AssertionError as exc:
        import traceback

        traceback.print_exc()
        print(f"FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
