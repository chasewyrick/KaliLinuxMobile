#!/usr/bin/env bash
# Run the bridge smoke test locally (requires Python 3.10+ and aiohttp).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

python3 -m py_compile bridge/kali_bridge.py bridge/smoke_test.py
python3 bridge/smoke_test.py
