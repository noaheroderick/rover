#!/usr/bin/env python3
"""Drive two TT motors through a Cytron MDD3A on a Raspberry Pi 3."""

import argparse
from contextlib import ExitStack
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import logging
from pathlib import Path
import secrets
import signal
from threading import Event, Lock, Thread
from time import monotonic

WEB = Path(__file__).resolve().parent
LOOPBACK = "127.0.0.1"
MAX_SPEED = 65
COMMAND_TIMEOUT = 0.45
DRIVE = {
    "forward": (1, 1),
    "reverse": (-1, -1),
    "left": (-1, 1),
    "right": (1, -1),
    "stop": (0, 0),
}


class SimulatedMotor:
    """Report changed motor outputs without accessing the GPIO header."""

    def __init__(self, side):
        self.side = side
        self._value = 0.0

    @property
    def value(self):
        return self._value

    @value.setter
    def value(self, value):
        if value != self._value:
            print(f"{self.side}: {value:+.2f}", flush=True)
            self._value = value


class Rover:
    def __init__(self, motors, polarity):
        self.motors = motors
        self.polarity = polarity
        self.lock = Lock()
        self.token = None
        self.sequence = 0
        self.deadline = None
        self.finished = Event()
        self.watchdog = Thread(target=self.watch, name="motor watchdog")

    def set_outputs(self, movement, speed):
        for motor, direction, sign in zip(
            self.motors, DRIVE[movement], self.polarity
        ):
            motor.value = direction * sign * speed / 100

    def stop(self):
        # Try both channels even if one operation fails.
        try:
            self.motors[0].value = 0
        finally:
            self.motors[1].value = 0
        self.deadline = None

    def connect(self):
        with self.lock:
            if self.finished.is_set():
                return None
            self.stop()
            self.sequence = 0
            self.token = secrets.token_urlsafe(24)
            return self.token

    def expire(self, now):
        if self.deadline is not None and now >= self.deadline:
            self.token = None
            self.stop()

    def command(self, token, sequence, movement, speed):
        with self.lock:
            now = monotonic()
            self.expire(now)
            if self.finished.is_set() or self.token is None or token != self.token:
                return "Control expired. Connect again."
            if sequence <= self.sequence:
                return "A newer command already arrived."
            self.sequence = sequence
            if movement == "stop" or speed == 0:
                self.stop()
            else:
                self.deadline = now + COMMAND_TIMEOUT
                try:
                    self.set_outputs(movement, speed)
                except Exception:
                    self.token = None
                    self.stop()
                    raise
        return None

    def watch(self):
        while not self.finished.wait(0.025):
            with self.lock:
                try:
                    self.expire(monotonic())
                except Exception:
                    logging.exception("Watchdog could not stop the motors")

    def close(self):
        self.finished.set()
        self.watchdog.join()
        with self.lock:
            self.token = None
            self.stop()


class Handler(BaseHTTPRequestHandler):
    timeout = 1.0
    pages = {
        "/": ("index.html", "text/html"),
        "/drive.js": ("drive.js", "text/javascript"),
        "/style.css": ("style.css", "text/css"),
    }

    def log_message(self, format, *args):
        if not self.path.startswith("/api/"):
            super().log_message(format, *args)

    def reply(self, status, kind, body):
        self.send_response(status)
        self.send_header("Content-Type", f"{kind}; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'none'; script-src 'self'; style-src 'self'; "
            "connect-src 'self'; frame-ancestors 'none'; base-uri 'none'",
        )
        self.end_headers()
        try:
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            pass

    def json_reply(self, status, data):
        self.reply(status, "application/json", json.dumps(data).encode())

    def do_GET(self):
        if self.headers.get("Host") != self.server.host_header:
            self.json_reply(HTTPStatus.FORBIDDEN, {"error": "Use the local controller URL."})
            return
        page = self.pages.get(self.path)
        if page is None:
            self.json_reply(HTTPStatus.NOT_FOUND, {"error": "Page unavailable."})
            return
        filename, kind = page
        self.reply(HTTPStatus.OK, kind, (WEB / filename).read_bytes())

    def do_POST(self):
        host = self.server.host_header
        if self.headers.get("Host") != host or self.headers.get("Origin") != f"http://{host}":
            self.json_reply(HTTPStatus.FORBIDDEN, {"error": "Use the local controller URL."})
            return
        if self.path == "/api/connect":
            token = self.server.rover.connect()
            if token is None:
                self.json_reply(HTTPStatus.SERVICE_UNAVAILABLE, {"error": "Controller is shutting down."})
                return
            self.json_reply(HTTPStatus.OK, {
                "token": token,
                "mode": self.server.mode,
            })
            return
        if self.path != "/api/drive":
            self.json_reply(HTTPStatus.NOT_FOUND, {"error": "Command unavailable."})
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 512 or self.headers.get_content_type() != "application/json":
                raise ValueError
            data = json.loads(self.rfile.read(length))
            token = data["token"]
            sequence = data["sequence"]
            movement = data["movement"]
            speed = data["speed"]
            if (
                not isinstance(token, str)
                or type(sequence) is not int
                or sequence < 1
                or not isinstance(movement, str)
                or movement not in DRIVE
                or type(speed) is not int
                or not 0 <= speed <= MAX_SPEED
            ):
                raise ValueError
        except (ValueError, KeyError, TypeError, TimeoutError):
            self.json_reply(HTTPStatus.BAD_REQUEST, {"error": "Invalid drive command."})
            return
        try:
            error = self.server.rover.command(token, sequence, movement, speed)
        except Exception:
            self.log_error("GPIO command failed.")
            self.json_reply(HTTPStatus.INTERNAL_SERVER_ERROR, {"error": "Motor output failed."})
            return
        if error:
            self.json_reply(HTTPStatus.CONFLICT, {"error": error})
        else:
            self.json_reply(HTTPStatus.OK, {"ok": True})


def interrupt(*_):
    raise KeyboardInterrupt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--dry-run", action="store_true", help="Simulate GPIO outputs.")
    parser.add_argument("--invert-left", action="store_true")
    parser.add_argument("--invert-right", action="store_true")
    args = parser.parse_args()
    if not 1024 <= args.port <= 65535:
        parser.error("Use a port between 1024 and 65535.")

    for sig in (signal.SIGINT, signal.SIGTERM):
        signal.signal(sig, interrupt)

    with ExitStack() as resources:
        if args.dry_run:
            motors = [SimulatedMotor("left"), SimulatedMotor("right")]
        else:
            try:
                from gpiozero import Motor
            except ImportError:
                parser.exit(1, "Install python3-gpiozero and python3-lgpio on Raspberry Pi OS.\n")
            motors = [
                resources.enter_context(Motor(forward=17, backward=27)),
                resources.enter_context(Motor(forward=22, backward=23)),
            ]

        polarity = (-1 if args.invert_left else 1, -1 if args.invert_right else 1)
        with ThreadingHTTPServer((LOOPBACK, args.port), Handler) as server:
            rover = Rover(motors, polarity)
            server.rover = rover
            server.host_header = f"{LOOPBACK}:{args.port}"
            server.mode = "Simulation" if args.dry_run else "GPIO"
            rover.watchdog.start()
            print(f"{server.mode} controller at http://{server.host_header}", flush=True)
            try:
                server.serve_forever()
            except KeyboardInterrupt:
                pass
            finally:
                rover.close()


if __name__ == "__main__":
    main()
