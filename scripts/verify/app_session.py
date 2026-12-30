"""Input, geometry and session helpers for the native app verifier."""

import base64
import json
import re
import shutil
import threading
import time
from pathlib import Path

import harness

FIXTURE = "WieldFixture"
WIELD = "Wield"
FIXTURE_WINDOW = "Wield Fixture"
GAP = 8


class Interference(Exception):
    pass


def contains(frame, point):
    return (
        frame["x"] <= point[0] <= frame["x"] + frame["width"]
        and frame["y"] <= point[1] <= frame["y"] + frame["height"]
    )


def close(first, second, tolerance=3):
    return all(abs(first[side] - second[side]) <= tolerance for side in ("x", "y", "width", "height"))


def adjacent(panel, anchor, tolerance=3):
    below = abs(panel["y"] - (anchor["y"] + anchor["height"] + GAP)) <= tolerance
    above = abs(panel["y"] + panel["height"] - (anchor["y"] - GAP)) <= tolerance
    return abs(panel["x"] - anchor["x"]) <= tolerance and (below or above)


def union(frames):
    left = min(frame["x"] for frame in frames)
    top = min(frame["y"] for frame in frames)
    right = max(frame["x"] + frame["width"] for frame in frames)
    bottom = max(frame["y"] + frame["height"] for frame in frames)
    return {"x": left, "y": top, "width": right - left, "height": bottom - top}


def show(frame):
    if not frame:
        return "none"
    return "x=%g y=%g w=%g h=%g" % (frame["x"], frame["y"], frame["width"], frame["height"])


def is_yellow(rgb):
    return len(rgb) == 3 and rgb[0] > 200 and rgb[1] > 180 and rgb[2] < 120


def is_magenta(rgb):
    return len(rgb) == 3 and rgb[0] > 180 and rgb[1] < 110 and rgb[2] > 180


def pointed_block(text):
    return "<pointed_content>\n%s\n</pointed_content>" % text


def screen_blocks(text):
    return [f"<pointed_window>\nApp: {FIXTURE}\nWindow: {FIXTURE_WINDOW}\n",
            "</pointed_window>\n" + pointed_block(text)]


def user_text(message):
    content = message["content"]
    if isinstance(content, str):
        return content
    return next(part["text"] for part in content if part["type"] == "text")


def image_url(message):
    if isinstance(message["content"], str):
        return None
    return next((part["image_url"]["url"] for part in message["content"] if part["type"] == "image_url"), None)


class Run:
    def __init__(self, evidence, session):
        self.e = evidence
        self.session = session
        self.headless = session["headless"]
        self.focus_kept = "while Wield stays in the background" if self.headless else "while %s keeps focus" % FIXTURE
        self.focus_rule = (
            "neither app ever active" if self.headless else "%s frontmost and active the whole time" % FIXTURE
        )
        self.directory = Path(session["directory"])
        self.wield = harness.Wield(session["socket"])
        self.fixture = json.loads((self.directory / "fixture.json").read_text())
        self.screen_recording = self.wield.state()["screenRecording"]
        self.resigned_before = 0

    def fixture_now(self):
        return harness.read_json(self.directory / "fixture.json") or self.fixture

    def in_front(self, state):
        fixture = self.fixture_now()
        if self.headless:
            return not state["active"] and not fixture["active"]
        return (
            state.get("frontmostApp") == FIXTURE
            and fixture["active"]
            and fixture["timesResignedActive"] == self.resigned_before
        )

    def front(self, state):
        fixture = self.fixture_now()
        if self.headless:
            return "Wield active=%s, %s active=%s" % (state["active"], FIXTURE, fixture["active"])
        return "frontmost app %s, %s active=%s, lost focus %d times" % (
            state.get("frontmostApp"), FIXTURE, fixture["active"],
            fixture["timesResignedActive"] - self.resigned_before,
        )

    def frame(self, element):
        return self.fixture[element]["frame"]

    def text(self, element):
        return self.fixture[element]["text"]

    def point(self, element):
        point = self.fixture[element]["point"]
        return point["x"], point["y"]

    def expect(self, scenario, check, predicate, expected, observe, timeout=5.0):
        met, state = self.wield.wait(predicate, timeout)
        try:
            observed = observe(state)
        except (KeyError, IndexError, TypeError) as missing:
            observed = "state has no %s" % missing
        self.e.check(scenario, check, met, expected, observed)
        return state

    def move(self, x, y):
        self.wield.move(x, y)
        self.pointer_must_be_at(x, y)

    def click(self, x, y):
        self.wield.click(x, y)
        self.pointer_must_be_at(x, y)

    def pointer_must_be_at(self, x, y):
        pointer = self.wield.state()["pointer"]
        if abs(pointer["x"] - x) > 2 or abs(pointer["y"] - y) > 2:
            raise Interference(
                "the pointer is at %g, %g right after the run put it at %g, %g; "
                "a person or another program moved it" % (pointer["x"], pointer["y"], x, y)
            )

    def shot(self, name):
        if not self.screen_recording and not self.headless:
            return
        state = self.wield.state()
        frames = [state["settingsFrame"]] if state.get("settingsFrame") else [self.fixture["window"]]
        if state["panel"]["open"]:
            frames.append(state["panel"]["frame"])
        self.wield.screenshot(self.e.picture_path(name), union(frames))

    def settle(self):
        state = self.wield.state()
        if state["pointMode"]["active"]:
            self.wield.key("escape")
        if state["panel"]["open"]:
            self.wield.key("escape")
        self.wield.wait(lambda s: not s["pointMode"]["active"] and not s["panel"]["open"])
        if harness.STUB_API in state["connections"]:
            self.wield.select_connection(harness.STUB_API)
            if not self.headless and (state.get("frontmostApp") != FIXTURE or not self.fixture_now()["active"]):
                harness.run("open", harness.FIXTURE_APP)
                self.wield.wait(lambda s: s.get("frontmostApp") == FIXTURE and self.fixture_now()["active"])
        self.resigned_before = self.fixture_now()["timesResignedActive"]

    def requests(self):
        return sorted((self.directory / "requests").glob("*.json"))

    def commands(self):
        return sorted((self.directory / "command").glob("*.stdin.txt"))

    def point_at(self, scenario, element):
        x, y = self.point(element)
        self.move(x, y)
        self.wield.shortcut("point")
        self.expect(
            scenario, "the point-mode shortcut shows the overlay",
            lambda s: s["pointMode"]["active"], "overlay active", lambda s: s["pointMode"],
        )
        self.move(x + 1, y)

    def pick(self, scenario, element):
        x, y = self.point(element)
        self.click(x + 1, y)
        return self.expect(
            scenario, "a click closes the overlay and opens the chat panel",
            lambda s: s["panel"]["open"] and not s["pointMode"]["active"],
            "panel open, overlay gone",
            lambda s: "panel open=%s, overlay active=%s" % (s["panel"]["open"], s["pointMode"]["active"]),
        )

    def ask(self, scenario, question):
        """Types a question and presses Return. Returns the request the stub
        model received, the final state, and how many distinct lengths the
        reply had while it arrived."""
        before = self.wield.state()["panel"]["messages"]
        requests_before = len(self.requests())
        self.wield.type(question)
        typed = self.expect(
            scenario, 'typing "%s" fills the panel %s' % (question, self.focus_kept),
            lambda s: s["panel"]["draft"] == question and self.in_front(s),
            'draft "%s", %s' % (question, self.focus_rule),
            lambda s: 'draft "%s", panel key=%s, first responder %s, %s' % (
                s["panel"]["draft"], s["panel"]["key"], s["panel"]["firstResponder"], self.front(s)),
        )
        if typed["panel"].get("draft") != question:
            self.shot("typing-lost")
        self.wield.key("return")
        lengths = set()
        deadline = time.monotonic() + 8
        while True:
            state = self.wield.state()
            panel = state["panel"]
            messages = panel.get("messages", [])
            if messages and messages[-1]["role"] == "assistant":
                lengths.add(len(messages[-1]["text"]))
            if (len(messages) == len(before) + 2 and not panel["streaming"]) or time.monotonic() > deadline:
                break
            time.sleep(0.02)
        requests = self.requests()
        request = json.loads(requests[-1].read_text()) if len(requests) > requests_before else None
        return request, state, len(lengths - {0})

    def image_samples(self, scenario, request, name):
        """Saves the image the stub model received and returns its size and
        sample colours, or None when there is no image to check."""
        if self.headless:
            return None
        if not self.screen_recording:
            self.e.blocked(
                scenario, "the request carries a screenshot",
                "Screen Recording is off for Wield. Turn it on in System Settings > "
                "Privacy & Security > Screen & System Audio Recording, then run again.",
            )
            return None
        url = image_url(request["body"]["messages"][1])
        if not self.e.check(
            scenario, "the request carries a PNG screenshot", bool(url) and url.startswith("data:image/png;base64,"),
            "a data:image/png URL in the first user message", (url or "none")[:40],
        ):
            return None
        path = self.e.directory / "requests" / ("%03d-%s.png" % (request["number"], name))
        path.parent.mkdir(exist_ok=True)
        path.write_bytes(base64.b64decode(url.split(",", 1)[1]))
        return json.loads(harness.run(harness.FIXTURE_BINARY, "pixel", path).stdout)

    def collect(self):
        for name in ("requests", "command"):
            source = self.directory / name
            if source.exists():
                shutil.copytree(source, self.e.directory / name, dirs_exist_ok=True)
        pid = self.session["pids"]["WieldVerify"]
        log = harness.run(
            "/usr/bin/log", "show", "--start", self.session["started"], "--info", "--style", "compact",
            "--predicate", 'subsystem == "com.airshiplabs.wield" AND processID == %d' % pid,
        ).stdout
        (self.e.directory / ("wield-%d.log" % pid)).write_text(log)
        return log


class Watch:
    """Samples, for as long as it is open, what of Wield and the fixture a
    person at this Mac could see or lose focus to."""

    def __init__(self, run):
        self.run = run
        self.seen = set()
        self.samples = 0
        self.done = threading.Event()
        self.thread = threading.Thread(target=self.sample, daemon=True)

    def __enter__(self):
        self.thread.start()
        return self

    def __exit__(self, *_):
        self.done.set()
        self.thread.join()

    def sample(self):
        while not self.done.wait(0.05):
            try:
                state = self.run.wield.state()
            except harness.Failure:
                continue
            self.samples += 1
            self.seen.update("%s window in view" % name for name in state["windowsInView"])
            if state["active"]:
                self.seen.add("Wield active")
            if self.run.fixture_now()["active"]:
                self.seen.add("%s active" % FIXTURE)


def cdhash(app):
    signature = harness.run("codesign", "-dvvv", app, check=False).stderr
    found = re.search(r"^CDHash=(\w+)", signature, re.MULTILINE)
    return found.group(1) if found else "unsigned"


def watch(read, wanted, seconds):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        value = read()
        if wanted(value):
            return value
        time.sleep(0.1)
    return None


def app_in_the_way(run):
    """Returns the name of an app other than the fixture and Wield that is in
    front, or None. Takes one picture first: Wield's first screen capture is
    when macOS shows its screen recording alert, if one is due."""
    ours = (FIXTURE, WIELD)

    def front():
        return run.wield.state().get("frontmostApp")

    if watch(front, lambda name: name in ours, 5.0) is None:
        return front()
    if run.screen_recording:
        run.wield.screenshot(run.directory / "first-capture.png")
    return watch(front, lambda name: name not in ours, 1.5)
