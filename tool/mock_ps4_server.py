#!/usr/bin/env python3
"""Mock Playtime Guard PS4 service for testing the mobile app without a PS4.

It speaks the same HTTP/JSON API on port 34288 as the real C service
(`service/http_api.c` in ps4-playtime-guard) and simulates the timer state
machine (idle / running / paused / expiring, session & daily scopes).

Usage:
    python tool/mock_ps4_server.py

Then point the phone app at this computer's LAN IP on the same Wi-Fi.
Only for local testing - do not expose it to the internet.
"""
from __future__ import annotations

import argparse
import json
import socket
import threading
import time
from datetime import date
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any

VERSION = "1.1.1"
GAME_TITLE_ID = "CUSA00001"
DEFAULT_PORT = 34288
EXPIRING_SECONDS = 2.5


def _to_int(value: Any, fallback: int = 0) -> int:
    if isinstance(value, bool):
        return fallback
    if isinstance(value, (int, float)):
        return int(value)
    if isinstance(value, str):
        try:
            return int(value.strip())
        except ValueError:
            return fallback
    return fallback


class GuardState:
    """Thread-safe simulation of the PS4 Playtime Guard engine."""

    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.phase = "idle"
        self.parental_enabled = False
        self.pin = ""
        self.mode = "in_game"
        self.scope = "session"
        self.limit_seconds = 0
        self.remaining_seconds = 0.0
        self.used_today_seconds = 0.0
        self.default_minutes = 60
        self.default_mode = "in_game"
        self.default_scope = "session"
        self.power_action = "turn_off"
        self.last_error = ""
        self.warned_5m = False
        self.warned_1m = False
        self.warned_15s = False
        self.budget_date = date.today().isoformat()
        self.last_tick = time.monotonic()
        self.expiring_until = 0.0
        # The mock pretends a game is running and active so timers count.
        self.game_running = True
        self.game_active = True

    # -- internal helpers (call with lock held) -----------------------------
    def _tick_locked(self) -> None:
        now = time.monotonic()
        dt = max(0.0, now - self.last_tick)
        self.last_tick = now

        if self.phase == "running" and dt > 0:
            self.remaining_seconds -= dt
            self.used_today_seconds += dt
            if self.remaining_seconds <= 300:
                self.warned_5m = True
            if self.remaining_seconds <= 60:
                self.warned_1m = True
            if self.remaining_seconds <= 15:
                self.warned_15s = True
            if self.remaining_seconds <= 0:
                self.remaining_seconds = 0.0
                self.phase = "expiring"
                self.expiring_until = now + EXPIRING_SECONDS
        elif self.phase == "expiring" and now >= self.expiring_until:
            self.phase = "idle"
            self.limit_seconds = 0
            self.remaining_seconds = 0.0

    def _daily_remaining_locked(self) -> float:
        return max(0.0, self.default_minutes * 60 - self.used_today_seconds)

    def _snapshot_locked(self) -> dict[str, Any]:
        return {
            "version": VERSION,
            "state": self.phase,
            "mode": self.mode,
            "scope": self.scope,
            "limitSeconds": int(self.limit_seconds),
            "remainingSeconds": int(round(max(0.0, self.remaining_seconds))),
            "dailyRemainingSeconds": int(round(self._daily_remaining_locked())),
            "usedTodaySeconds": int(round(self.used_today_seconds)),
            "budgetDate": self.budget_date,
            "defaultMinutes": self.default_minutes,
            "defaultMode": self.default_mode,
            "defaultScope": self.default_scope,
            "powerAction": self.power_action,
            "warnExtra": True,
            "closeGame": True,
            "startWithSystem": False,
            "parentalEnabled": self.parental_enabled,
            "warned5m": self.warned_5m,
            "warned1m": self.warned_1m,
            "warned15s": self.warned_15s,
            "gameRunning": self.game_running,
            "gameActive": self.game_active,
            "gameTitleId": GAME_TITLE_ID,
            "shutdownAvailable": True,
            "restAvailable": True,
            "autorunAvailable": True,
            "autorunEnabled": False,
            "lastError": self.last_error,
        }

    # -- public API ----------------------------------------------------------
    def configure_pin(self, pin: str | None) -> None:
        with self.lock:
            self.pin = pin or ""
            self.parental_enabled = bool(self.pin)

    def pin_error(self, pin: Any) -> tuple[int, str] | None:
        """Returns (status, error) when the parental lock rejects [pin]."""
        with self.lock:
            if not self.parental_enabled:
                return None
            if not isinstance(pin, str) or not pin:
                return 403, "Parental PIN required."
            if pin != self.pin:
                return 403, "Incorrect Parental PIN."
            return None

    def tick(self) -> None:
        with self.lock:
            self._tick_locked()

    def snapshot(self) -> dict[str, Any]:
        with self.lock:
            self._tick_locked()
            return self._snapshot_locked()

    def start(self, minutes: int, mode: str, scope: str) -> tuple[int, str]:
        with self.lock:
            self._tick_locked()
            if not (1 <= minutes <= 720):
                return 400, "Limit must be between 1 and 720 minutes."
            if mode not in ("in_game", "session"):
                return 400, "Invalid mode."
            if scope not in ("session", "daily"):
                return 400, "Invalid scope."
            if self.phase == "expiring":
                return 409, "Playtime limit is already expiring."

            self.default_minutes = minutes
            self.default_mode = mode
            self.default_scope = scope
            self.mode = mode
            self.scope = scope
            self.limit_seconds = minutes * 60
            self.warned_5m = False
            self.warned_1m = False
            self.warned_15s = False
            self.last_error = ""

            daily_exhausted = False
            if scope == "daily":
                available = self._daily_remaining_locked()
                if available <= 0:
                    daily_exhausted = True
                    self.remaining_seconds = 15.0
                    self.warned_5m = True
                    self.warned_1m = True
                    self.warned_15s = True
                else:
                    self.remaining_seconds = available
            else:
                self.remaining_seconds = float(minutes * 60)

            counting = (mode == "session" and not daily_exhausted) or (
                self.game_running and self.game_active
            )
            self.phase = "running" if counting else "armed"
            self.last_tick = time.monotonic()
            return 200, ""

    def extend(self, minutes: int) -> tuple[int, str]:
        with self.lock:
            self._tick_locked()
            if not (1 <= minutes <= 240):
                return 400, "Extension must be between 1 and 240 minutes."
            if self.phase not in ("armed", "running", "paused"):
                return 409, "No active timer to extend."
            added = minutes * 60
            self.remaining_seconds = min(self.remaining_seconds + added, 720 * 60)
            if self.remaining_seconds > self.limit_seconds:
                self.limit_seconds = int(round(self.remaining_seconds))
            if self.scope == "daily":
                # Extra time granted by the parent is refunded to today's usage.
                self.used_today_seconds = max(0.0, self.used_today_seconds - added)
            if self.remaining_seconds > 300:
                self.warned_5m = False
            if self.remaining_seconds > 60:
                self.warned_1m = False
            if self.remaining_seconds > 15:
                self.warned_15s = False
            return 200, ""

    def toggle_pause(self) -> tuple[int, str]:
        with self.lock:
            self._tick_locked()
            if self.phase in ("idle", "expiring"):
                return 409, "No active timer to pause or resume."
            if self.phase == "paused":
                counting = (self.mode == "session") or (
                    self.game_running and self.game_active
                )
                self.phase = "running" if counting else "armed"
            else:
                self.phase = "paused"
            self.last_tick = time.monotonic()
            return 200, ""

    def cancel(self) -> tuple[int, str]:
        with self.lock:
            self._tick_locked()
            if self.phase == "expiring":
                return 409, "Shutdown is already in progress."
            self.phase = "idle"
            self.limit_seconds = 0
            self.remaining_seconds = 0.0
            self.warned_5m = False
            self.warned_1m = False
            self.warned_15s = False
            return 200, ""

    def test_notify(self) -> tuple[int, str]:
        return 200, ""


STATE = GuardState()


class Handler(BaseHTTPRequestHandler):
    server_version = f"PlaytimeGuardMock/{VERSION}"
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt: str, *args: Any) -> None:  # noqa: A003
        print(f"[mock] {self.address_string()} - {fmt % args}", flush=True)

    def _send_json(self, status: int, payload: dict[str, Any]) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(body)
        self.close_connection = True

    def _send_error_json(self, status: int, message: str) -> None:
        self._send_json(status, {"error": message})

    def do_OPTIONS(self) -> None:  # noqa: N802
        self._send_json(200, {})

    def do_GET(self) -> None:  # noqa: N802
        path = self.path.split("?", 1)[0]
        if path == "/api/status":
            self._send_json(200, STATE.snapshot())
        else:
            self._send_error_json(404, "Endpoint not found.")

    def do_POST(self) -> None:  # noqa: N802
        path = self.path.split("?", 1)[0]
        length = _to_int(self.headers.get("Content-Length"), 0)
        raw = self.rfile.read(length) if length > 0 else b""
        try:
            data = json.loads(raw.decode("utf-8")) if raw else {}
        except (UnicodeDecodeError, json.JSONDecodeError):
            data = None
        if not isinstance(data, dict):
            self._send_error_json(400, "Expected JSON object.")
            return

        rc = 404
        err = "Endpoint not found."

        # Same protection rules as the real service: actions require the
        # parental PIN while it is enabled; /api/test-notify stays open.
        protected = {"/api/start", "/api/extend", "/api/pause", "/api/cancel"}
        if path in protected:
            denied = STATE.pin_error(data.get("pin"))
            if denied is not None:
                self._send_error_json(*denied)
                return

        if path == "/api/start":
            rc, err = STATE.start(
                _to_int(data.get("minutes"), STATE.default_minutes),
                str(data.get("mode") or STATE.default_mode),
                str(data.get("scope") or STATE.default_scope),
            )
        elif path == "/api/extend":
            rc, err = STATE.extend(_to_int(data.get("minutes"), 15))
        elif path == "/api/pause":
            rc, err = STATE.toggle_pause()
        elif path == "/api/cancel":
            rc, err = STATE.cancel()
        elif path == "/api/test-notify":
            rc, err = STATE.test_notify()

        if rc >= 300:
            self._send_error_json(rc, err)
        else:
            self._send_json(200, STATE.snapshot())


def _local_ips() -> list[str]:
    ips: set[str] = set()
    try:
        hostname = socket.gethostname()
        for ip in socket.gethostbyname_ex(hostname)[2]:
            if not ip.startswith("127."):
                ips.add(ip)
    except OSError:
        pass
    try:
        probe = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        probe.connect(("8.8.8.8", 80))
        ips.add(probe.getsockname()[0])
        probe.close()
    except OSError:
        pass
    return sorted(ips)


def _ticker(stop: threading.Event) -> None:
    while not stop.wait(0.2):
        STATE.tick()


def main() -> None:
    parser = argparse.ArgumentParser(description="Mock Playtime Guard PS4 service")
    parser.add_argument("--host", default="0.0.0.0", help="bind address (default: all interfaces)")
    parser.add_argument("--port", type=int, default=DEFAULT_PORT, help=f"port (default: {DEFAULT_PORT})")
    parser.add_argument(
        "--pin",
        default="",
        help="enable the parental lock with this PIN (e.g. 1122)",
    )
    args = parser.parse_args()
    STATE.configure_pin(args.pin)

    stop = threading.Event()
    threading.Thread(target=_ticker, args=(stop,), daemon=True).start()

    class ReusableServer(ThreadingHTTPServer):
        allow_reuse_address = True
        daemon_threads = True

    try:
        server = ReusableServer((args.host, args.port), Handler)
    except OSError as exc:
        print(f"Could not listen on port {args.port}: {exc}", flush=True)
        raise SystemExit(1) from exc

    print("=" * 58, flush=True)
    print("  Playtime Guard - MOCK PS4 service (for testing only)", flush=True)
    print("=" * 58, flush=True)
    print(f"  Listening on port {args.port}", flush=True)
    if STATE.parental_enabled:
        print("  Parental PIN lock: ENABLED", flush=True)
    else:
        print("  Parental PIN lock: disabled", flush=True)
    for ip in _local_ips():
        print(f"  -> Enter this IP in the phone app: {ip}", flush=True)
    print("  Press Ctrl+C to stop.", flush=True)
    print(flush=True)

    try:
        server.serve_forever(poll_interval=0.3)
    except KeyboardInterrupt:
        print("\nStopping mock server...", flush=True)
    finally:
        stop.set()
        server.server_close()


if __name__ == "__main__":
    main()
