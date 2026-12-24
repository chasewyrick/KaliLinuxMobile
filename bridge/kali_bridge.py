#!/usr/bin/env python3
"""Kali Mobile Bridge.

A small authenticated HTTP + WebSocket agent that runs on a Kali Linux host
(or in the Kali container) and gives the Kali Linux Mobile iOS app:

  * host / OS / resource status
  * tool availability checks
  * non-interactive command execution
  * interactive PTY terminal sessions (xterm.js talks to this over WebSocket)

Only one thing protects this service: a bearer token. Treat the token like a
root password, keep the bridge on a trusted LAN or a private tailnet, and put
it behind TLS (for example Caddy or Tailscale Serve) if it crosses untrusted
networks.
"""

from __future__ import annotations

import argparse
import asyncio
import contextlib
import getpass
import hmac
import json
import logging
import os
import platform
import re
import secrets
import shutil
import signal
import socket
import subprocess
import sys
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

try:
    from aiohttp import WSMsgType, web
except ImportError:  # pragma: no cover - helpful message for fresh installs
    sys.stderr.write(
        "Kali Mobile Bridge needs aiohttp.\n"
        "Install it with:  sudo apt install python3-aiohttp\n"
        "or:               python3 -m pip install -r bridge/requirements.txt\n"
    )
    raise SystemExit(1)

VERSION = "1.0.0"
SERVICE_NAME = "kali-mobile-bridge"
DEFAULT_PORT = 8787
MAX_COMMAND_LENGTH = 8192
MAX_OUTPUT_BYTES = 512 * 1024
TICKET_TTL_SECONDS = 60
MAX_TICKETS = 32
BINARY_NAME_RE = re.compile(r"^[A-Za-z0-9._+-]{1,80}$")

IS_POSIX = os.name == "posix"
if IS_POSIX:
    import fcntl
    import pty
    import struct
    import termios

# Optional ConPTY support when the bridge is hosted on Windows (development
# convenience). On Kali/Linux the POSIX PTY path is always used.
WINPTY = None
if os.name == "nt":
    try:
        import winpty as WINPTY  # type: ignore[no-redef]
    except Exception:  # pragma: no cover - depends on optional package
        WINPTY = None

log = logging.getLogger("kali-mobile")


# ---------------------------------------------------------------------------
# State and helpers
# ---------------------------------------------------------------------------


@dataclass
class BridgeState:
    token: str
    token_path: Path | None
    shell: str
    home: str
    tickets: dict[str, float] = field(default_factory=dict)


def _read_os_release() -> dict[str, str]:
    info: dict[str, str] = {}
    for candidate in (Path("/etc/os-release"), Path("/usr/lib/os-release")):
        try:
            text = candidate.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for line in text.splitlines():
            if "=" not in line or line.lstrip().startswith("#"):
                continue
            key, value = line.split("=", 1)
            info[key.strip()] = value.strip().strip('"').strip("'")
        break
    return info


def _is_kali(os_release: dict[str, str]) -> bool:
    haystack = " ".join(
        os_release.get(key, "") for key in ("ID", "ID_LIKE", "NAME", "PRETTY_NAME")
    ).lower()
    return "kali" in haystack


def _uptime_seconds() -> float | None:
    try:
        return float(Path("/proc/uptime").read_text(encoding="utf-8").split()[0])
    except (OSError, ValueError, IndexError):
        return None


def _memory_usage() -> dict[str, Any] | None:
    try:
        values: dict[str, int] = {}
        for line in Path("/proc/meminfo").read_text(encoding="utf-8").splitlines():
            if ":" not in line:
                continue
            key, rest = line.split(":", 1)
            parts = rest.strip().split()
            if parts and parts[0].isdigit():
                values[key] = int(parts[0]) * 1024
        total = values.get("MemTotal", 0)
        available = values.get("MemAvailable", values.get("MemFree", 0))
        if total <= 0:
            return None
        used = max(0, total - available)
        return {
            "total_bytes": total,
            "used_bytes": used,
            "percent": round(used / total * 100.0, 1),
        }
    except OSError:
        return None


def _disk_usage(path: str) -> dict[str, Any] | None:
    try:
        usage = shutil.disk_usage(path)
    except OSError:
        return None
    if usage.total <= 0:
        return None
    return {
        "total": usage.total,
        "used": usage.used,
        "free": usage.free,
        "percent": round(usage.used / usage.total * 100.0, 1),
    }


def _addresses() -> list[str]:
    found: list[str] = []

    def add(ip: str) -> None:
        ip = ip.strip()
        if ip and ip not in found and not ip.startswith("127.") and ":" not in ip:
            found.append(ip)

    try:
        result = subprocess.run(
            ["hostname", "-I"], capture_output=True, text=True, timeout=2, check=False
        )
        for token in result.stdout.split():
            add(token)
    except (OSError, subprocess.SubprocessError):
        pass

    if not found:
        try:
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
                sock.settimeout(0.25)
                sock.connect(("10.255.255.255", 1))
                add(sock.getsockname()[0])
        except OSError:
            pass

    return found[:8]


def _username() -> str:
    try:
        return getpass.getuser()
    except Exception:  # pragma: no cover - very unusual environments
        return os.environ.get("USER") or os.environ.get("USERNAME") or "unknown"


def _resolve_token(explicit_file: str | None) -> tuple[str, Path | None]:
    env_token = os.environ.get("KALI_MOBILE_TOKEN", "").strip()
    if env_token:
        if len(env_token) < 16:
            raise RuntimeError("KALI_MOBILE_TOKEN must be at least 16 characters long.")
        return env_token, None

    candidate = explicit_file or os.environ.get("KALI_MOBILE_TOKEN_FILE")
    path = (
        Path(candidate).expanduser()
        if candidate
        else Path.home() / ".config" / "kali-mobile" / "token"
    )

    if path.exists():
        token = path.read_text(encoding="utf-8").strip()
        if len(token) < 16:
            raise RuntimeError(f"Access token in {path} is too short; delete it to regenerate.")
        return token, path

    path.parent.mkdir(parents=True, exist_ok=True)
    token = secrets.token_urlsafe(32)
    try:
        fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    except FileExistsError:
        token = path.read_text(encoding="utf-8").strip()
    else:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(token + "\n")
        with contextlib.suppress(OSError):
            os.chmod(path, 0o600)
    return token, path


def _shell_environment(state: BridgeState) -> dict[str, str]:
    env = os.environ.copy()
    try:
        import pwd

        user = pwd.getpwuid(os.getuid()).pw_name
    except Exception:
        user = _username()

    env.update(
        {
            "TERM": "xterm-256color",
            "COLORTERM": "truecolor",
            "LANG": env.get("LANG") or "C.UTF-8",
            "HOME": state.home,
            "USER": user,
            "LOGNAME": user,
            "SHELL": state.shell,
            "HISTFILE": env.get("HISTFILE") or str(Path(state.home) / ".bash_history"),
        }
    )
    if not env.get("LC_ALL") and os.path.exists("/usr/lib/locale/C.utf8"):
        env["LC_ALL"] = "C.UTF-8"

    path_parts = [p for p in env.get("PATH", "").split(os.pathsep) if p]
    for candidate in (
        "/usr/local/sbin",
        "/usr/local/bin",
        "/usr/sbin",
        "/usr/bin",
        "/sbin",
        "/bin",
        str(Path(state.home) / ".local" / "bin"),
    ):
        if candidate not in path_parts and os.path.isdir(candidate):
            path_parts.append(candidate)
    env["PATH"] = os.pathsep.join(dict.fromkeys(path_parts))
    return env


def _authorized(request: web.Request, state: BridgeState) -> bool:
    header = request.headers.get("Authorization", "")
    if not header.lower().startswith("bearer "):
        return False
    supplied = header[7:].strip()
    if not supplied:
        return False
    # Compare bytes so unusual non-ASCII header values cannot raise TypeError.
    return hmac.compare_digest(supplied.encode("utf-8", "replace"), state.token.encode("utf-8"))


def _unauthorized() -> web.Response:
    return web.json_response(
        {"error": "unauthorized", "message": "Missing or invalid access token."},
        status=401,
    )


async def _json_body(request: web.Request) -> dict[str, Any] | None:
    try:
        body = await request.json()
    except (json.JSONDecodeError, ValueError, UnicodeDecodeError):
        return None
    return body if isinstance(body, dict) else None


def _clamp_int(value: Any, minimum: int, maximum: int, fallback: int) -> int:
    try:
        number = int(value)
    except (TypeError, ValueError):
        return fallback
    return max(minimum, min(maximum, number))


def _decode_output(data: bytes) -> tuple[str, bool]:
    truncated = len(data) > MAX_OUTPUT_BYTES
    if truncated:
        data = data[:MAX_OUTPUT_BYTES]
    return data.decode("utf-8", errors="replace"), truncated


# ---------------------------------------------------------------------------
# HTTP handlers
# ---------------------------------------------------------------------------


@web.middleware
async def _security_headers(request: web.Request, handler: web.Handler) -> web.StreamResponse:
    try:
        response = await handler(request)
    except web.HTTPException as exc:
        response = exc
    response.headers.setdefault("Cache-Control", "no-store")
    response.headers.setdefault("X-Content-Type-Options", "nosniff")
    response.headers.setdefault("Referrer-Policy", "no-referrer")
    return response


async def root(_request: web.Request) -> web.Response:
    return web.json_response(
        {
            "service": SERVICE_NAME,
            "version": VERSION,
            "description": "Authenticated bridge for the Kali Linux Mobile iOS app.",
            "authentication": "Bearer token required for all /api and /ws endpoints.",
        }
    )


async def health(request: web.Request) -> web.Response:
    state: BridgeState = request.app["state"]
    if not _authorized(request, state):
        return _unauthorized()
    os_release = _read_os_release()
    return web.json_response(
        {
            "status": "ok",
            "service": SERVICE_NAME,
            "version": VERSION,
            "hostname": socket.gethostname(),
            "is_kali": _is_kali(os_release),
            "platform": platform.system(),
            "time": int(time.time()),
        }
    )


async def status(request: web.Request) -> web.Response:
    state: BridgeState = request.app["state"]
    if not _authorized(request, state):
        return _unauthorized()

    os_release = _read_os_release()
    pretty = os_release.get("PRETTY_NAME") or f"{platform.system()} {platform.release()}".strip()
    return web.json_response(
        {
            "hostname": socket.gethostname(),
            "os": pretty,
            "os_id": os_release.get("ID", ""),
            "kernel": platform.release(),
            "architecture": platform.machine() or "unknown",
            "uptime_seconds": _uptime_seconds(),
            "user": _username(),
            "home": state.home,
            "shell": state.shell,
            "is_kali": _is_kali(os_release),
            "kali_version": os_release.get("VERSION_ID") or os_release.get("VERSION") or None,
            "addresses": _addresses(),
            "disk": _disk_usage(state.home),
            "memory": _memory_usage(),
            "cpu_count": os.cpu_count(),
            "bridge_version": VERSION,
            "platform": platform.system(),
        }
    )


async def check_tools(request: web.Request) -> web.Response:
    state: BridgeState = request.app["state"]
    if not _authorized(request, state):
        return _unauthorized()

    body = await _json_body(request)
    if body is None or not isinstance(body.get("binaries"), list):
        return web.json_response(
            {"error": "bad_request", "message": "Expected JSON body: {\"binaries\": [...]}."},
            status=400,
        )
    binaries = body["binaries"]
    if len(binaries) > 300:
        return web.json_response(
            {"error": "bad_request", "message": "Too many binaries requested (max 300)."},
            status=400,
        )

    results: dict[str, Any] = {}
    for raw_name in binaries:
        if not isinstance(raw_name, str):
            continue
        name = raw_name.strip()
        if not BINARY_NAME_RE.match(name):
            results[name] = {"installed": False, "path": None}
            continue
        path = shutil.which(name)
        results[name] = {"installed": bool(path), "path": path}
    return web.json_response({"tools": results})


async def run_command(request: web.Request) -> web.Response:
    state: BridgeState = request.app["state"]
    if not _authorized(request, state):
        return _unauthorized()

    body = await _json_body(request)
    if body is None:
        return web.json_response(
            {"error": "bad_request", "message": "Expected a JSON body."}, status=400
        )
    command = body.get("command")
    if not isinstance(command, str) or not command.strip():
        return web.json_response(
            {"error": "bad_request", "message": "command must be a non-empty string."},
            status=400,
        )
    if len(command) > MAX_COMMAND_LENGTH:
        return web.json_response(
            {"error": "bad_request", "message": "command is too long."}, status=400
        )
    timeout = _clamp_int(body.get("timeout_seconds"), 1, 120, 30)

    env = _shell_environment(state)
    env["TERM"] = "dumb"
    started = time.monotonic()
    try:
        process = await asyncio.create_subprocess_shell(
            command,
            stdin=asyncio.subprocess.DEVNULL,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.PIPE,
            cwd=state.home,
            env=env,
            start_new_session=IS_POSIX,
        )
    except OSError as exc:
        return web.json_response(
            {"error": "spawn_failed", "message": f"Could not start command: {exc}"},
            status=500,
        )

    assert process.stdout is not None and process.stderr is not None
    stdout_task = asyncio.create_task(process.stdout.read())
    stderr_task = asyncio.create_task(process.stderr.read())
    timed_out = False
    try:
        try:
            await asyncio.wait_for(process.wait(), timeout=timeout)
        except asyncio.TimeoutError:
            timed_out = True
            await _terminate_process(process)
        raw_stdout = await stdout_task
        raw_stderr = await stderr_task
    except asyncio.CancelledError:
        stdout_task.cancel()
        stderr_task.cancel()
        await _terminate_process(process)
        raise

    stdout, cut_out = _decode_output(raw_stdout or b"")
    stderr, cut_err = _decode_output(raw_stderr or b"")
    return web.json_response(
        {
            "stdout": stdout,
            "stderr": stderr,
            "exit_code": process.returncode if process.returncode is not None else -1,
            "timed_out": timed_out,
            "truncated": cut_out or cut_err,
            "duration_ms": int((time.monotonic() - started) * 1000),
            "command": command,
        }
    )


async def _terminate_process(process: asyncio.subprocess.Process) -> None:
    if process.returncode is not None:
        return
    if IS_POSIX:
        with contextlib.suppress(ProcessLookupError, PermissionError, OSError):
            os.killpg(process.pid, signal.SIGTERM)
        try:
            await asyncio.wait_for(process.wait(), timeout=1.5)
            return
        except asyncio.TimeoutError:
            pass
        with contextlib.suppress(ProcessLookupError, PermissionError, OSError):
            os.killpg(process.pid, signal.SIGKILL)
        with contextlib.suppress(Exception):
            await asyncio.wait_for(process.wait(), timeout=1.5)
        return

    # Windows development fallback: terminate the whole process tree so child
    # processes do not keep stdout/stderr pipes open.
    with contextlib.suppress(OSError, subprocess.SubprocessError):
        await asyncio.to_thread(
            subprocess.run,
            ["taskkill", "/PID", str(process.pid), "/T", "/F"],
            capture_output=True,
            timeout=5,
            check=False,
        )
    with contextlib.suppress(ProcessLookupError, OSError):
        process.kill()
    with contextlib.suppress(Exception):
        await asyncio.wait_for(process.wait(), timeout=1.5)


async def terminal_ticket(request: web.Request) -> web.Response:
    state: BridgeState = request.app["state"]
    if not _authorized(request, state):
        return _unauthorized()

    now = time.monotonic()
    state.tickets = {key: expiry for key, expiry in state.tickets.items() if expiry > now}
    if len(state.tickets) >= MAX_TICKETS:
        # Drop the oldest ticket rather than failing a legitimate reconnect.
        oldest = min(state.tickets, key=state.tickets.get)
        state.tickets.pop(oldest, None)
    ticket = secrets.token_urlsafe(32)
    state.tickets[ticket] = now + TICKET_TTL_SECONDS
    return web.json_response({"ticket": ticket, "expires_in": TICKET_TTL_SECONDS})


# ---------------------------------------------------------------------------
# Terminal sessions
# ---------------------------------------------------------------------------


class PosixPtySession:
    """Interactive shell attached to a real POSIX pseudo-terminal."""

    def __init__(self, state: BridgeState):
        self.state = state
        self.pid: int | None = None
        self.master_fd: int | None = None
        self.queue: asyncio.Queue[bytes | None] | None = None
        self.exit_code: int | None = None
        self.loop: asyncio.AbstractEventLoop | None = None

    async def start(self) -> None:
        self.loop = asyncio.get_running_loop()
        env = _shell_environment(self.state)
        try:
            pid, fd = pty.fork()
        except OSError as exc:
            raise RuntimeError(f"Could not allocate a pseudo-terminal: {exc}") from exc

        if pid == 0:  # child
            try:
                os.chdir(self.state.home)
                argv0 = "-" + os.path.basename(self.state.shell)
                os.execvpe(self.state.shell, [argv0], env)
            except BaseException:
                os._exit(127)

        self.pid = pid
        self.master_fd = fd
        self.queue = asyncio.Queue()
        os.set_blocking(fd, False)
        self.loop.add_reader(fd, self._on_readable)

    def _on_readable(self) -> None:
        if self.loop is None or self.queue is None or self.master_fd is None:
            return
        while True:
            try:
                chunk = os.read(self.master_fd, 65536)
            except BlockingIOError:
                return
            except OSError:
                chunk = b""
            if not chunk:
                with contextlib.suppress(Exception):
                    self.loop.remove_reader(self.master_fd)
                self.queue.put_nowait(None)
                return
            self.queue.put_nowait(chunk)

    async def read(self) -> bytes | None:
        assert self.queue is not None
        return await self.queue.get()

    async def write(self, data: bytes) -> None:
        if self.master_fd is None:
            raise OSError("terminal is closed")
        view = memoryview(data)
        while view:
            try:
                written = os.write(self.master_fd, view)
                view = view[written:]
            except BlockingIOError:
                await asyncio.sleep(0.01)

    def resize(self, rows: int, cols: int) -> None:
        if self.master_fd is None:
            return
        with contextlib.suppress(OSError):
            winsize = struct.pack("HHHH", rows, cols, 0, 0)
            fcntl.ioctl(self.master_fd, termios.TIOCSWINSZ, winsize)

    async def wait(self) -> int:
        if self.exit_code is not None:
            return self.exit_code
        if self.pid is None:
            return -1
        try:
            _, wait_status = await asyncio.to_thread(os.waitpid, self.pid, 0)
        except ChildProcessError:
            self.exit_code = self.exit_code if self.exit_code is not None else 0
            return self.exit_code
        if os.WIFEXITED(wait_status):
            self.exit_code = os.WEXITSTATUS(wait_status)
        elif os.WIFSIGNALED(wait_status):
            self.exit_code = 128 + os.WTERMSIG(wait_status)
        else:
            self.exit_code = 1
        return self.exit_code

    async def terminate(self) -> None:
        if self.master_fd is None and self.pid is None:
            return
        if self.loop is not None and self.master_fd is not None:
            with contextlib.suppress(Exception):
                self.loop.remove_reader(self.master_fd)

        if self.exit_code is None and self.pid is not None:
            for sig, wait_for in ((signal.SIGHUP, 0.2), (signal.SIGTERM, 0.3), (signal.SIGKILL, 0)):
                with contextlib.suppress(ProcessLookupError, PermissionError, OSError):
                    os.killpg(self.pid, sig)
                if wait_for:
                    try:
                        await asyncio.wait_for(self.wait(), timeout=wait_for)
                        break
                    except asyncio.TimeoutError:
                        continue
                else:
                    with contextlib.suppress(Exception):
                        await asyncio.wait_for(self.wait(), timeout=1.0)

        if self.master_fd is not None:
            with contextlib.suppress(OSError):
                os.close(self.master_fd)
            self.master_fd = None
        self.pid = None


class WindowsPtySession:
    """ConPTY-backed interactive terminal for Windows hosts (via pywinpty).

    This is a convenience for running the bridge on a Windows PC. It gives the
    iOS app a real terminal, but it runs Windows shells and whatever tools are
    installed on Windows, not Kali Linux tools. Use the Docker container or a
    Kali host for the full Kali toolset.
    """

    def __init__(self, state: BridgeState):
        self.state = state
        self.pty = None
        self.pid: int | None = None
        self.exit_code: int | None = None

    async def start(self) -> None:
        if WINPTY is None:
            raise RuntimeError("pywinpty is not installed")
        self.pty = WINPTY.PTY(80, 24)
        shell = self.state.shell or _default_shell()
        cmdline = None
        shell_name = os.path.basename(shell).lower()
        if shell_name.startswith("powershell") or shell_name.startswith("pwsh"):
            cmdline = "-NoLogo"
        await asyncio.to_thread(self.pty.spawn, shell, cmdline, self.state.home)
        self.pid = int(self.pty.pid)

    async def read(self) -> bytes | None:
        if self.pty is None:
            return None
        while True:
            try:
                chunk = await asyncio.to_thread(self.pty.read, True)
            except Exception:
                return None
            if chunk:
                return chunk.encode("utf-8", errors="replace")
            try:
                if not self.pty.isalive():
                    return None
            except Exception:
                return None

    async def write(self, data: bytes) -> None:
        if self.pty is None:
            raise OSError("terminal is closed")
        text = data.decode("utf-8", errors="replace")
        if not text:
            return
        try:
            await asyncio.to_thread(self.pty.write, text)
        except Exception as exc:
            raise OSError(str(exc)) from exc

    def resize(self, rows: int, cols: int) -> None:
        if self.pty is None:
            return
        with contextlib.suppress(Exception):
            self.pty.set_size(cols, rows)

    async def wait(self) -> int:
        if self.pty is None:
            return self.exit_code if self.exit_code is not None else -1
        for _ in range(100):
            try:
                if not self.pty.isalive():
                    status = self.pty.get_exitstatus()
                    self.exit_code = int(status) if status is not None else -1
                    return self.exit_code
            except Exception:
                break
            await asyncio.sleep(0.02)
        return self.exit_code if self.exit_code is not None else -1

    async def terminate(self) -> None:
        pty_session = self.pty
        self.pty = None
        if pty_session is None:
            return
        with contextlib.suppress(Exception):
            pty_session.cancel_io()
        if self.pid:
            with contextlib.suppress(Exception):
                await asyncio.to_thread(
                    subprocess.run,
                    ["taskkill", "/PID", str(self.pid), "/T", "/F"],
                    capture_output=True,
                    timeout=5,
                    check=False,
                )
        self.pid = None


class PipeSession:
    """Fallback used when pywinpty is unavailable on Windows.

    It is not a real PTY, so full-screen curses tools and Ctrl+C will not
    behave like they do on Linux. Production deployments should use Kali.
    """

    def __init__(self, state: BridgeState):
        self.state = state
        self.process: asyncio.subprocess.Process | None = None
        self.pid: int | None = None

    async def start(self) -> None:
        env = _shell_environment(self.state)
        if os.name == "nt":
            exe = os.environ.get("COMSPEC", "cmd.exe")
            args = [exe, "/Q"]
        else:
            args = ["/bin/sh"]
        self.process = await asyncio.create_subprocess_exec(
            *args,
            stdin=asyncio.subprocess.PIPE,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.STDOUT,
            cwd=self.state.home,
            env=env,
        )
        self.pid = self.process.pid

    async def read(self) -> bytes | None:
        assert self.process is not None and self.process.stdout is not None
        chunk = await self.process.stdout.read(65536)
        return chunk or None

    async def write(self, data: bytes) -> None:
        if self.process is None or self.process.stdin is None:
            raise OSError("terminal is closed")
        self.process.stdin.write(data)
        await self.process.stdin.drain()

    def resize(self, rows: int, cols: int) -> None:
        return

    async def wait(self) -> int:
        if self.process is None:
            return -1
        return await self.process.wait()

    async def terminate(self) -> None:
        if self.process is None:
            return
        if self.process.returncode is None:
            with contextlib.suppress(ProcessLookupError, OSError):
                self.process.terminate()
            try:
                await asyncio.wait_for(self.process.wait(), timeout=1.0)
            except asyncio.TimeoutError:
                with contextlib.suppress(ProcessLookupError, OSError):
                    self.process.kill()
                with contextlib.suppress(Exception):
                    await asyncio.wait_for(self.process.wait(), timeout=1.0)
        self.process = None
        self.pid = None


async def _pump_output(ws: web.WebSocketResponse, session: PosixPtySession | WindowsPtySession | PipeSession) -> None:
    try:
        while True:
            chunk = await session.read()
            if chunk is None:
                break
            await ws.send_bytes(chunk)
        code = await session.wait()
        await ws.send_str(json.dumps({"type": "exit", "code": code}))
    except (ConnectionResetError, RuntimeError):
        pass
    finally:
        if not ws.closed:
            with contextlib.suppress(Exception):
                await ws.close()


async def _pump_input(ws: web.WebSocketResponse, session: PosixPtySession | WindowsPtySession | PipeSession) -> None:
    async for message in ws:
        if message.type == WSMsgType.TEXT:
            try:
                payload = json.loads(message.data)
            except (json.JSONDecodeError, ValueError):
                await ws.send_str(json.dumps({"type": "error", "message": "invalid_json"}))
                continue
            if not isinstance(payload, dict):
                continue
            kind = payload.get("type")
            if kind == "input":
                text = payload.get("data")
                if not isinstance(text, str):
                    continue
                if len(text) > 65536:
                    text = text[:65536]
                try:
                    await session.write(text.encode("utf-8", errors="replace"))
                except OSError:
                    return
            elif kind == "resize":
                cols = _clamp_int(payload.get("cols"), 20, 400, 80)
                rows = _clamp_int(payload.get("rows"), 5, 200, 24)
                session.resize(rows, cols)
            elif kind == "ping":
                await ws.send_str(json.dumps({"type": "pong", "time": int(time.time())}))
            else:
                await ws.send_str(
                    json.dumps({"type": "error", "message": f"unknown_type:{kind}"})
                )
        elif message.type == WSMsgType.BINARY:
            try:
                await session.write(bytes(message.data))
            except OSError:
                return
        elif message.type in (
            WSMsgType.CLOSE,
            WSMsgType.CLOSING,
            WSMsgType.CLOSED,
            WSMsgType.ERROR,
        ):
            break


async def terminal_websocket(request: web.Request) -> web.StreamResponse:
    state: BridgeState = request.app["state"]
    ticket = request.query.get("ticket", "")
    now = time.monotonic()
    expiry = state.tickets.pop(ticket, None) if ticket else None
    if expiry is None or expiry < now:
        return web.json_response(
            {"error": "unauthorized", "message": "Terminal ticket missing, invalid, or expired."},
            status=401,
        )

    ws = web.WebSocketResponse(heartbeat=25.0, autoping=True, max_msg_size=128 * 1024)
    await ws.prepare(request)

    session: PosixPtySession | WindowsPtySession | PipeSession
    if IS_POSIX:
        session = PosixPtySession(state)
    elif WINPTY is not None:
        session = WindowsPtySession(state)
    else:
        session = PipeSession(state)
    try:
        await session.start()
    except Exception as exc:  # noqa: BLE001 - report startup failure to the client
        log.exception("failed to start terminal session")
        await ws.send_str(json.dumps({"type": "error", "message": f"spawn_failed: {exc}"}))
        await ws.close()
        return ws

    await ws.send_str(
        json.dumps(
            {
                "type": "ready",
                "shell": state.shell,
                "cwd": state.home,
                "pid": session.pid,
                "pty": not isinstance(session, PipeSession),
            }
        )
    )

    out_task = asyncio.create_task(_pump_output(ws, session))
    in_task = asyncio.create_task(_pump_input(ws, session))
    try:
        done, pending = await asyncio.wait(
            {out_task, in_task}, return_when=asyncio.FIRST_COMPLETED
        )
        for task in pending:
            task.cancel()
        await asyncio.gather(*pending, return_exceptions=True)
        for task in done:
            with contextlib.suppress(Exception):
                task.result()
    finally:
        await session.terminate()
        if not ws.closed:
            with contextlib.suppress(Exception):
                await ws.close()
    return ws


# ---------------------------------------------------------------------------
# App factory / entrypoint
# ---------------------------------------------------------------------------


def create_app(state: BridgeState) -> web.Application:
    app = web.Application(client_max_size=1 * 1024 * 1024, middlewares=[_security_headers])
    app["state"] = state
    app.router.add_get("/", root)
    app.router.add_get("/api/v1/health", health)
    app.router.add_get("/api/v1/status", status)
    app.router.add_post("/api/v1/tools/check", check_tools)
    app.router.add_post("/api/v1/run", run_command)
    app.router.add_post("/api/v1/terminal/ticket", terminal_ticket)
    app.router.add_get("/ws/terminal", terminal_websocket)
    return app


def _default_shell() -> str:
    env_shell = os.environ.get("KALI_MOBILE_SHELL", "").strip()
    if env_shell and os.path.exists(env_shell):
        return env_shell
    if os.path.exists("/bin/bash"):
        return "/bin/bash"
    return "/bin/sh" if os.path.exists("/bin/sh") else os.environ.get("COMSPEC", "cmd.exe")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Kali Mobile Bridge for the iOS app")
    parser.add_argument(
        "--host",
        default=os.environ.get("KALI_MOBILE_HOST", "0.0.0.0"),
        help="address to bind (default: 0.0.0.0, env KALI_MOBILE_HOST)",
    )
    parser.add_argument(
        "--port",
        type=int,
        default=int(os.environ.get("KALI_MOBILE_PORT", str(DEFAULT_PORT))),
        help=f"port to bind (default: {DEFAULT_PORT}, env KALI_MOBILE_PORT)",
    )
    parser.add_argument(
        "--token-file",
        default=os.environ.get("KALI_MOBILE_TOKEN_FILE"),
        help="file holding the access token (created with mode 600 if missing)",
    )
    parser.add_argument(
        "--shell",
        default=os.environ.get("KALI_MOBILE_SHELL", ""),
        help="shell for terminal sessions (default: /bin/bash)",
    )
    parser.add_argument("--version", action="version", version=f"%(prog)s {VERSION}")
    return parser


def main(argv: list[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    logging.basicConfig(
        level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s"
    )
    try:
        token, token_path = _resolve_token(args.token_file)
    except (OSError, RuntimeError) as exc:
        log.error("Could not set up the access token: %s", exc)
        return 1

    state = BridgeState(
        token=token,
        token_path=token_path,
        shell=args.shell or _default_shell(),
        home=str(Path.home()),
    )
    app = create_app(state)

    print(f"Kali Mobile Bridge {VERSION}")
    print(f"Listening on   http://{args.host}:{args.port}")
    if token_path is not None:
        print(f"Token file     {token_path}")
    else:
        print("Token source   KALI_MOBILE_TOKEN environment variable")
    if IS_POSIX:
        terminal_backend = "POSIX pseudo-terminal"
    elif WINPTY is not None:
        terminal_backend = "Windows ConPTY pseudo-terminal (pywinpty)"
    else:
        terminal_backend = "Windows pipe fallback (install pywinpty for a real PTY)"
    print("Terminal       " + terminal_backend)
    print("Add this server URL and the token in Kali Linux Mobile, then connect.")
    sys.stdout.flush()

    web.run_app(
        app,
        host=args.host,
        port=args.port,
        access_log=None,
        print=None,
        shutdown_timeout=5.0,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
