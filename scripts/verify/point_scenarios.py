"""Pointing and screen region checks against the fixture app."""

import json
import os
import signal

import harness
from app_session import (
    FIXTURE, GAP, adjacent, close, contains, is_magenta, is_yellow, pointed_block, screen_blocks, show, user_text,
)


def point_and_ask(run):
    name = "point_and_ask"
    label = run.text("label")
    run.point_at(name, "label")
    hovered = run.expect(
        name, "hovering the label outlines it and names the app and text",
        lambda s: close(s["pointMode"]["outline"], run.frame("label"))
        and s["pointMode"]["chip"].startswith(FIXTURE) and label[:40] in s["pointMode"]["chip"],
        'outline %s, chip "%s  %s…"' % (show(run.frame("label")), FIXTURE, label[:40]),
        lambda s: 'outline %s, chip "%s"' % (show(s["pointMode"].get("outline")), s["pointMode"].get("chip")),
    )
    run.shot("overlay-on-label")

    picked = run.pick(name, "label")
    outline = hovered["pointMode"].get("outline") or run.frame("label")
    run.e.check(
        name, "the panel opens next to the label", adjacent(picked["panel"]["frame"], outline),
        "left edges aligned, %d points above or below %s" % (GAP, show(outline)), show(picked["panel"]["frame"]),
    )
    run.e.check(
        name, "the panel header names the app and the text",
        picked["panel"].get("chipTitle") == FIXTURE and label[:40] in picked["panel"].get("chipSnippet", ""),
        '%s, "%s…"' % (FIXTURE, label[:40]),
        '%s, "%s"' % (picked["panel"].get("chipTitle"), picked["panel"].get("chipSnippet")),
    )
    run.expect(
        name, "opening the panel does not activate Wield" if run.headless
        else "opening the panel does not take focus from %s" % FIXTURE,
        run.in_front, run.focus_rule, run.front,
    )
    run.shot("panel-open")

    question = "What does this say?"
    request, state, pieces = run.ask(name, question)
    if not run.e.check(name, "the stub model received a request", request is not None, "one new request", "none"):
        return
    body = request["body"]
    system = body["messages"][0]["content"]
    reply = 'Stub reply %d. You asked: "%s"' % (request["number"], question)
    run.e.check(
        name, "the request goes to the chat completions path with the model, streaming on",
        (request["path"], body["model"], body["stream"]) == ("/v1/chat/completions", "stub-ok", True),
        "/v1/chat/completions, stub-ok, stream true", "%s, %s, stream %s" % (request["path"], body["model"], body["stream"]),
    )
    run.e.check(
        name, "the API key from the Keychain is sent as a bearer token",
        request["headers"].get("Authorization") == "Bearer " + harness.STUB_API_KEY,
        "Bearer " + harness.STUB_API_KEY, request["headers"].get("Authorization"),
    )
    context = screen_blocks(label)
    run.e.check(
        name, "window and text blocks reach the model",
        system.startswith("You are Wield") and all(line in system for line in context),
        " / ".join(context), system,
    )
    run.e.check(
        name, "the question is the user message", user_text(body["messages"][1]) == question,
        question, user_text(body["messages"][1]),
    )
    samples = run.image_samples(name, request, "label")
    if samples:
        frame = run.frame("label")
        ratio, wanted = samples["width"] / samples["height"], frame["width"] / frame["height"]
        run.e.check(
            name, "the screenshot shows the label: its shape and its yellow background",
            abs(ratio - wanted) / wanted < 0.1 and is_yellow(samples["bottomLeft"]) and is_yellow(samples["bottomRight"]),
            "width/height near %.1f, yellow bottom corners" % wanted,
            "%dx%d (%.1f), bottom corners rgb %s and %s" % (
                samples["width"], samples["height"], ratio, samples["bottomLeft"], samples["bottomRight"]),
        )
        run.e.check(
            name, "the system prompt says a screenshot is attached",
            "A screenshot of what they pointed at is attached." in system, "the sentence is present", system[-80:],
        )
    messages = state["panel"]["messages"]
    run.e.check(
        name, "the panel shows the question and the model's reply",
        [message["text"] for message in messages] == [question, reply], [question, reply],
        [message["text"] for message in messages],
    )
    run.e.check(
        name, "the reply streams in, piece by piece", pieces >= 2,
        "the reply text seen at 2 or more lengths while arriving", "%d lengths seen" % pieces,
    )
    run.e.check(
        name, "the panel shows the connection and model", state["selectedConnection"] == "Stub API · stub-ok",
        "Stub API · stub-ok", state["selectedConnection"],
    )
    run.shot("reply")

    follow_up = "And the quarter before?"
    request, state, _ = run.ask(name, follow_up)
    if run.e.check(name, "a second question sends a second request", request is not None, "one new request", "none"):
        sent = [(message["role"], user_text(message)) for message in request["body"]["messages"][1:]]
        wanted = [("user", question), ("assistant", reply), ("user", follow_up)]
        run.e.check(name, "the second request carries the whole conversation", sent == wanted, wanted, sent)
        run.e.check(
            name, "the panel shows four messages", len(state["panel"]["messages"]) == 4,
            4, len(state["panel"]["messages"]),
        )
    run.shot("second-turn")

    run.wield.key("escape")
    run.expect(
        name, "Esc closes the panel %s" % run.focus_kept,
        lambda s: not s["panel"]["open"] and run.in_front(s),
        "panel closed, %s" % run.focus_rule,
        lambda s: "panel open=%s, %s" % (s["panel"]["open"], run.front(s)),
    )


def secure_fields(run):
    name = "secure_fields"
    probe = "Wield fixture sample"
    for field in ("plain", "password", "changing"):
        run.point_at(name, field)
        hovered = run.expect(
            name, "point mode outlines the %s field" % field,
            lambda s: close(s["pointMode"]["outline"], run.frame(field))
            and s["pointMode"]["role"] == "AXTextField",
            show(run.frame(field)), lambda s: show(s["pointMode"].get("outline")),
        )
        chip = hovered["pointMode"].get("chip")
        if field == "plain":
            run.e.check(name, "the ordinary field chip shows its text",
                        run.text(field) in (chip or ""), run.text(field), chip)
            run.shot("plain-hover")
        elif field == "changing":
            run.e.check(name, "the field is readable before it becomes secure",
                        run.text(field) in (chip or ""), "visible fixture text", "checked the chip")
            os.kill(run.session["pids"]["WieldFixture"], signal.SIGUSR1)
            harness.wait_for("the new secure subrole", lambda: run.fixture_now()["secure"])
        else:
            run.e.check(name, "the %s chip shows only the app" % field, chip == FIXTURE, FIXTURE,
                        "app only" if chip == FIXTURE else "unexpected chip")
            run.shot(field + "-hover")
        picked = run.pick(name, field)
        request, state, _ = run.ask(name, "What kind of field is this?")
        if not run.e.check(name, "the stub received the %s request" % field, request is not None,
                           "one new request", "none"):
            return
        system = request["body"]["messages"][0]["content"]
        identifies_field = "App: " + FIXTURE in system and "Element: " in system
        if field == "plain":
            run.e.check(name, "the request captures the ordinary field value",
                        identifies_field and pointed_block(run.text(field)) in system,
                        "ordinary field value only", "checked the system message")
        else:
            run.e.check(
                name, "the %s request identifies the app without sending field text" % field,
                identifies_field and "\n<pointed_content>\n" not in system,
                "app and element only", "checked the system message",
            )
        run.e.check(
            name, "the %s probe is absent from the overlay, panel, prompt and chat history" % field,
            probe not in json.dumps([hovered, picked, request, state]), "no probe", "checked all four records",
        )
        run.shot(field + "-reply")
        run.settle()
    attempted = (run.directory / "fixture.json.secure-read").exists()
    run.e.check(name, "no value or selection was requested from either secure field",
                not attempted, "no secure read", "read" if attempted else "no secure read")
    log = run.collect()
    run.e.check(name, "the probe is absent from the app log", probe not in log, "no probe", "checked app log")


def paragraph_and_widen(run):
    name = "paragraph_and_widen"
    first, second = run.point("paragraph1"), run.point("paragraph2")
    paragraph = run.text("paragraph2")

    def only_second(state):
        outline = state["pointMode"]["outline"]
        return contains(outline, second) and not contains(outline, first) and state["pointMode"]["widenedLevels"] == 0

    def both(state):
        outline = state["pointMode"]["outline"]
        return contains(outline, second) and contains(outline, first) and state["pointMode"]["widenedLevels"] == 1

    def observed(state):
        return 'outline %s, widened %d, chip "%s"' % (
            show(state["pointMode"].get("outline")), state["pointMode"]["widenedLevels"], state["pointMode"].get("chip"))

    run.point_at(name, "paragraph2")
    run.expect(
        name, "hovering the second paragraph outlines that paragraph only",
        lambda s: only_second(s) and paragraph[:40] in s["pointMode"]["chip"],
        'outline around %s only, chip with "%s…"' % (show(run.frame("paragraph2")), paragraph[:40]), observed,
    )
    run.shot("overlay-on-paragraph")
    run.wield.scroll(30)
    run.expect(name, "scrolling up widens the outline to the whole text", both, "outline around both paragraphs, widened 1", observed)
    run.shot("overlay-widened")
    run.wield.scroll(-30)
    run.expect(name, "scrolling down narrows it back", only_second, "outline around the second paragraph only, widened 0", observed)

    run.pick(name, "paragraph2")
    request, _, _ = run.ask(name, "Summarise this paragraph.")
    if run.e.check(name, "the stub model received a request", request is not None, "one new request", "none"):
        system = request["body"]["messages"][0]["content"]
        run.e.check(
            name, "the prompt holds the second paragraph and not the first",
            pointed_block(paragraph) in system and run.text("paragraph1") not in system,
            pointed_block(paragraph), system,
        )
    run.shot("paragraph-reply")


def drag_region(run):
    name = "drag_region"
    canvas = run.frame("canvas")
    region = {"x": canvas["x"] + 40, "y": canvas["y"] + 30, "width": canvas["width"] - 80, "height": canvas["height"] - 60}
    run.move(*run.point("canvas"))
    run.wield.shortcut("point")
    run.expect(
        name, "the point-mode shortcut shows the overlay",
        lambda s: s["pointMode"]["active"], "overlay active", lambda s: s["pointMode"],
    )
    run.wield.drag(region["x"], region["y"], region["x"] + region["width"], region["y"] + region["height"])
    state = run.expect(
        name, "dragging a rectangle opens the panel for the selected area",
        lambda s: s["panel"]["open"] and s["panel"]["chipSnippet"] == "Selected area" and s["panel"]["chipTitle"] == FIXTURE,
        '%s, "Selected area"' % FIXTURE,
        lambda s: 'panel open=%s, %s, "%s"' % (s["panel"]["open"], s["panel"].get("chipTitle"), s["panel"].get("chipSnippet")),
    )
    if not state["panel"]["open"]:
        return
    run.e.check(
        name, "the panel opens next to the dragged rectangle", adjacent(state["panel"]["frame"], region),
        "left edges aligned, %d points above or below %s" % (GAP, show(region)), show(state["panel"]["frame"]),
    )
    if not run.screen_recording:
        run.e.check(
            name, "with Screen Recording off the panel says so",
            "Screen Recording is off" in state["panel"].get("error", ""), "the notice", state["panel"].get("error"),
        )
    request, _, _ = run.ask(name, "What colour is this?")
    if not run.e.check(name, "the stub model received a request", request is not None, "one new request", "none"):
        return
    system = request["body"]["messages"][0]["content"]
    run.e.check(
        name, "the prompt describes a screen region and carries no pointed text",
        "Element: screen region" in system and "\n<pointed_content>\n" not in system,
        '"Element: screen region", no <pointed_content> block', system,
    )
    samples = run.image_samples(name, request, "region")
    if samples:
        ratio, wanted = samples["width"] / samples["height"], region["width"] / region["height"]
        corners = [samples[corner] for corner in ("center", "topLeft", "topRight", "bottomLeft", "bottomRight")]
        run.e.check(
            name, "the screenshot is the dragged rectangle: its shape, and magenta to every corner",
            abs(ratio - wanted) / wanted < 0.05 and all(is_magenta(rgb) for rgb in corners),
            "width/height near %.2f, centre and four corners magenta" % wanted,
            "%dx%d (%.2f), rgb %s" % (samples["width"], samples["height"], ratio, corners),
        )
    run.shot("region-reply")


def whole_window(run):
    if run.headless:
        run.e.not_covered.append("Whole-window AX, ScreenCaptureKit, menu and layout checks require the GitHub Mac.")
        return
    x, y = run.point("password")
    result = run.wield.send("verify-grounding", pid=run.fixture["pid"], x=x, y=y)
    for key, label in {
        "scan": "the active fixture window can be scanned",
        "ax": "AX finds the button and excludes the painted label",
        "mask": "the secure field and margin are masked in the marked PNG",
        "ocr": "Vision recovers the canvas label",
        "privacy": "no password appears in AX labels, OCR or Guide prompt",
        "partial": "a zero menu budget leaves a resumable scan",
        "voiceMenu": "Voice routes the exact menu item after a deep submenu",
        "depth": "a deep submenu leaves earlier and later commands available",
        "shortcut": "the closed menu reports the fixture shortcut",
        "menu": "the next scan discovers and presses a closed menu item",
        "tile": "the AX frame matches the left half",
        "restore": "restore returns to the original AX frame",
    }.items():
        observed = result.get(key + "Frame", result.get(key))
        run.e.check("whole_window", label, result.get(key) is True, True, observed)
    run.expect("whole_window", "the fixture received the menu action and restored its frame",
               lambda _: run.fixture_now()["menuPressed"] and run.fixture_now()["window"] == run.fixture["window"],
               run.fixture["window"], lambda _: run.fixture_now()["window"])
    attempted = (run.directory / "fixture.json.secure-read").exists()
    run.e.check("whole_window", "no secure AX value or selection was requested", not attempted, False, attempted)

    x, y = run.point("button")
    before = run.fixture_now()["buttonPresses"]
    try:
        guide = run.wield.send("verify-guide-overlay", pid=run.fixture["pid"], x=x, y=y)
        run.e.check("voice_guiding", "a passive Guide mark covers the button",
                    guide.get("visible") and guide.get("passive"), True, guide)
        run.move(x, y)
        run.click(x, y)
        run.expect("voice_guiding", "the fixture receives exactly one click through the mark",
                   lambda s: run.fixture_now()["buttonPresses"] == before + 1 and not s["active"],
                   before + 1, lambda _: run.fixture_now()["buttonPresses"])
    finally:
        run.wield.send("verify-guide-stop")
