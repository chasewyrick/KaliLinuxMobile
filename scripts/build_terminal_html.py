#!/usr/bin/env python3
"""Build KaliMobile/terminal.html with xterm.js inlined.

The iOS app ships a single self-contained HTML resource so the terminal works
offline (it only needs the WebSocket to the Kali bridge). Run this script to
regenerate it from the pinned, vendored xterm.js files.

    python3 scripts/build_terminal_html.py

xterm.js and xterm-addon-fit are MIT licensed; see THIRD_PARTY_NOTICES.md.
"""

from __future__ import annotations

import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
VENDOR = Path(__file__).resolve().parent / "vendor"
OUTPUT = ROOT / "KaliMobile" / "terminal.html"

ASSETS = {
    "xterm.css": "https://unpkg.com/xterm@5.3.0/css/xterm.css",
    "xterm.js": "https://unpkg.com/xterm@5.3.0/lib/xterm.js",
    "xterm-addon-fit.js": "https://unpkg.com/xterm-addon-fit@0.8.0/lib/xterm-addon-fit.js",
}

APP_CSS = r"""
html, body {
  margin: 0;
  padding: 0;
  width: 100%;
  height: 100%;
  background: #070B11;
  overflow: hidden;
  -webkit-text-size-adjust: 100%;
  -webkit-tap-highlight-color: transparent;
}
#terminal {
  position: fixed;
  inset: 0;
  box-sizing: border-box;
  padding: 8px 4px 8px 10px;
  background: #070B11;
}
#terminal .xterm {
  height: 100%;
}
#terminal .xterm-viewport {
  background-color: #070B11 !important;
  scrollbar-width: thin;
  -webkit-overflow-scrolling: touch;
}
#terminal .xterm-viewport::-webkit-scrollbar {
  width: 4px;
}
#terminal .xterm-viewport::-webkit-scrollbar-thumb {
  background: rgba(43, 166, 255, 0.35);
  border-radius: 4px;
}
#terminal .xterm-helper-textarea {
  font-size: 16px !important;
  -webkit-user-select: text;
}
"""

APP_JS = r"""
(function () {
  'use strict';

  var term = null;
  var fitAddon = null;
  var socket = null;
  var connectSeq = 0;
  var gotExit = false;
  var hadError = false;
  var resizeTimer = null;
  var connectTimer = null;

  var theme = {
    background: '#070B11',
    foreground: '#DCE7F7',
    cursor: '#4CC2FF',
    cursorAccent: '#070B11',
    selectionBackground: 'rgba(43, 166, 255, 0.35)',
    black: '#0B1220',
    red: '#FF5D6C',
    green: '#32E08B',
    yellow: '#FFD166',
    blue: '#2BA6FF',
    magenta: '#9D7CFF',
    cyan: '#5CE1E6',
    white: '#DCE7F7',
    brightBlack: '#61738D',
    brightRed: '#FF7A86',
    brightGreen: '#5BF0A8',
    brightYellow: '#FFE08A',
    brightBlue: '#6FD0FF',
    brightMagenta: '#B9A2FF',
    brightCyan: '#8CECF0',
    brightWhite: '#FFFFFF'
  };

  function notify(status, message) {
    try {
      if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.kaliTerminal) {
        window.webkit.messageHandlers.kaliTerminal.postMessage({
          type: 'status',
          status: status,
          message: message || ''
        });
      }
    } catch (error) {
      /* Native handler is unavailable when previewing in a desktop browser. */
    }
  }

  function init() {
    if (term) return;
    term = new Terminal({
      cursorBlink: true,
      cursorStyle: 'block',
      fontFamily: '"SF Mono", Menlo, Monaco, "Courier New", monospace',
      fontSize: 13,
      lineHeight: 1.22,
      letterSpacing: 0,
      scrollback: 6000,
      allowProposedApi: true,
      theme: theme
    });
    fitAddon = new FitAddon.FitAddon();
    term.loadAddon(fitAddon);
    term.open(document.getElementById('terminal'));
    var helper = document.querySelector('.xterm-helper-textarea');
    if (helper) {
      helper.setAttribute('autocapitalize', 'off');
      helper.setAttribute('autocorrect', 'off');
      helper.setAttribute('autocomplete', 'off');
      helper.setAttribute('spellcheck', 'false');
    }
    term.onData(function (data) {
      sendInput(data);
    });
    scheduleFit();
  }

  function sendInput(data) {
    if (socket && socket.readyState === 1) {
      try {
        socket.send(JSON.stringify({ type: 'input', data: data }));
      } catch (error) {
        /* Socket closed between the check and the send. */
      }
    }
  }

  function fit() {
    if (!term || !fitAddon) return;
    try {
      fitAddon.fit();
    } catch (error) {
      /* Layout is not ready yet. */
    }
  }

  function sendResize() {
    if (!socket || socket.readyState !== 1 || !term) return;
    try {
      socket.send(JSON.stringify({ type: 'resize', cols: term.cols, rows: term.rows }));
    } catch (error) {
      /* Ignore transient send failures. */
    }
  }

  function scheduleFit() {
    clearTimeout(resizeTimer);
    resizeTimer = setTimeout(function () {
      fit();
      sendResize();
    }, 70);
  }

  function closeSocket() {
    clearTimeout(connectTimer);
    connectTimer = null;
    if (!socket) return;
    var old = socket;
    socket = null;
    try {
      old.onopen = null;
      old.onmessage = null;
      old.onerror = null;
      old.onclose = null;
      old.close();
    } catch (error) {
      /* Already closed. */
    }
  }

  window.kaliConnect = function (config) {
    init();
    connectSeq += 1;
    var seq = connectSeq;
    closeSocket();
    gotExit = false;
    hadError = false;

    if (term) {
      try {
        term.reset();
      } catch (error) {
        /* Ignore reset failures. */
      }
    }
    notify('connecting', '');
    scheduleFit();

    var ws;
    try {
      ws = new WebSocket(config.url);
    } catch (error) {
      hadError = true;
      notify('error', 'Could not open the terminal stream. Tap Reconnect to try again.');
      return;
    }
    ws.binaryType = 'arraybuffer';
    socket = ws;

    clearTimeout(connectTimer);
    connectTimer = setTimeout(function () {
      if (seq !== connectSeq || socket !== ws) return;
      if (ws.readyState === 0) {
        hadError = true;
        try {
          ws.close();
        } catch (error) {
          /* Ignore close errors. */
        }
        notify('error', 'The terminal connection timed out. Tap Reconnect to try again.');
      }
    }, 9000);

    ws.onopen = function () {
      if (seq !== connectSeq || socket !== ws) return;
      clearTimeout(connectTimer);
      connectTimer = null;
      scheduleFit();
      notify('ready', '');
    };

    ws.onmessage = function (event) {
      if (seq !== connectSeq || socket !== ws) return;
      if (typeof event.data === 'string') {
        var message;
        try {
          message = JSON.parse(event.data);
        } catch (error) {
          return;
        }
        if (message.type === 'exit') {
          gotExit = true;
          var code = (message.code === null || message.code === undefined) ? '?' : message.code;
          if (term) {
            term.writeln('');
            term.writeln('\x1b[38;5;245m[session ended · exit ' + code + ']\x1b[0m');
          }
          notify('closed', 'The shell session ended (exit ' + code + ').');
        } else if (message.type === 'error') {
          var text = message.message || 'Terminal error';
          hadError = true;
          if (term) {
            term.writeln('');
            term.writeln('\x1b[38;5;203m[terminal error: ' + text + ']\x1b[0m');
          }
          notify('error', text);
        }
        return;
      }

      if (event.data instanceof ArrayBuffer) {
        if (term) term.write(new Uint8Array(event.data));
      } else if (event.data instanceof Blob) {
        event.data.arrayBuffer().then(function (buffer) {
          if (seq === connectSeq && socket === ws && term) {
            term.write(new Uint8Array(buffer));
          }
        });
      }
    };

    ws.onerror = function () {
      if (seq !== connectSeq || socket !== ws) return;
      clearTimeout(connectTimer);
      connectTimer = null;
      hadError = true;
      notify('error', 'Could not open the terminal stream. Check that the Kali bridge is reachable, then tap Reconnect.');
    };

    ws.onclose = function () {
      if (seq !== connectSeq || socket !== ws) return;
      clearTimeout(connectTimer);
      connectTimer = null;
      if (gotExit || hadError) return;
      notify('closed', 'The terminal connection closed. Tap Reconnect to start a new shell.');
      if (term) {
        term.writeln('');
        term.writeln('\x1b[38;5;245m[connection closed]\x1b[0m');
      }
    };
  };

  window.kaliInput = function (data) {
    if (typeof data === 'string') {
      sendInput(data);
    }
  };

  window.kaliFocus = function () {
    if (term) {
      try {
        term.focus();
      } catch (error) {
        /* Ignore focus failures. */
      }
    }
  };

  window.kaliClear = function () {
    if (term) {
      try {
        term.clear();
      } catch (error) {
        /* Ignore clear failures. */
      }
    }
  };

  window.kaliDisconnect = function () {
    connectSeq += 1;
    closeSocket();
    if (term) {
      try {
        term.reset();
      } catch (error) {
        /* Ignore reset failures. */
      }
    }
  };

  window.addEventListener('resize', scheduleFit);
  window.addEventListener('orientationchange', function () {
    setTimeout(scheduleFit, 260);
  });
  if (window.visualViewport) {
    window.visualViewport.addEventListener('resize', scheduleFit);
    window.visualViewport.addEventListener('scroll', scheduleFit);
  }
  document.addEventListener('visibilitychange', function () {
    if (!document.hidden) scheduleFit();
  });

  if (document.readyState === 'complete' || document.readyState === 'interactive') {
    setTimeout(init, 0);
  } else {
    window.addEventListener('DOMContentLoaded', init);
  }
})();
"""

HTML_TEMPLATE = r"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover">
<meta name="color-scheme" content="dark">
<title>Kali Linux Mobile Terminal</title>
<!-- xterm.js 5.3.0 and xterm-addon-fit 0.8.0 (MIT). Inlined by scripts/build_terminal_html.py. -->
<style>
/*__XTERM_CSS__*/
</style>
<style>
/*__APP_CSS__*/
</style>
</head>
<body>
<div id="terminal" aria-label="Kali Linux terminal"></div>
<script>
/*__XTERM_JS__*/
</script>
<script>
/*__FIT_JS__*/
</script>
<script>
/*__APP_JS__*/
</script>
</body>
</html>
"""


def ensure_asset(name: str, url: str) -> str:
    VENDOR.mkdir(parents=True, exist_ok=True)
    path = VENDOR / name
    if not path.exists() or path.stat().st_size == 0:
        print(f"Downloading {name} ...")
        request = urllib.request.Request(url, headers={"User-Agent": "kali-linux-mobile-build"})
        with urllib.request.urlopen(request, timeout=60) as response:
            data = response.read()
        if not data:
            raise RuntimeError(f"Empty download for {url}")
        path.write_bytes(data)
    text = path.read_text(encoding="utf-8")
    checks = {
        "xterm.css": ".xterm",
        "xterm.js": "Terminal",
        "xterm-addon-fit.js": "FitAddon",
    }
    if checks[name] not in text:
        raise RuntimeError(f"{name} does not look like the expected xterm asset")
    return text


def main() -> int:
    xterm_css = ensure_asset("xterm.css", ASSETS["xterm.css"]).replace("</style", "<\\/style")
    xterm_js = ensure_asset("xterm.js", ASSETS["xterm.js"]).replace("</script", "<\\/script")
    fit_js = ensure_asset("xterm-addon-fit.js", ASSETS["xterm-addon-fit.js"]).replace("</script", "<\\/script")

    html = HTML_TEMPLATE
    html = html.replace("/*__XTERM_CSS__*/", xterm_css)
    html = html.replace("/*__APP_CSS__*/", APP_CSS.strip())
    html = html.replace("/*__XTERM_JS__*/", xterm_js)
    html = html.replace("/*__FIT_JS__*/", fit_js)
    html = html.replace("/*__APP_JS__*/", APP_JS.strip())

    OUTPUT.write_text(html, encoding="utf-8", newline="\n")
    print(f"Wrote {OUTPUT} ({OUTPUT.stat().st_size:,} bytes, {len(html.splitlines()):,} lines)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
