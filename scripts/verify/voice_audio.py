"""Check speech lifecycle in a hooked process without launching UI or requesting permissions."""

import json
import os
import subprocess
import sys

import harness


CHECKS = {
    "finishEngine": "finish stops a running offline AVAudioEngine before ending audio",
    "cancelEngine": "cancel stops a running offline AVAudioEngine without finalizing",
    "segment": "early recognizer final keeps a held request open",
    "combined": "segment text survives until release",
    "blankHold": "silence stops a held session without restarting",
    "emptyChat": "an empty final stops Chat dictation and preserves the draft",
    "blankChat": "whitespace stops Chat dictation and preserves the draft",
    "declined": "a declined press cannot interrupt an earlier drain",
    "toggleLost": "Toggle keeps listening after a missing key-up",
    "toggleFinish": "the next Toggle press finishes without a prior key-up",
    "rollover": "timed rollover drains and continues into a second segment",
    "midRollover": "key release while rolling prevents a new segment",
    "audioLoss": "a gap in the audio stream discards partial text during drain",
    "speaker": "spoken text strips format and control characters and limits length",
    "oldRelease": "stale release cannot finish a newer activation",
    "sleep": "workspace sleep notification stops capture",
    "chat": "Chat dictation keeps the original draft and displays the echo warning",
    "continue": "Chat resumes after a final result without duplicating text",
    "typing": "switching to typing clears the warning and ignores late speech",
    "close": "closing Chat stops dictation",
    "press": "one capture on repeated press, partial text and echo warning",
    "release": "modifier-first release closes capture before waiting for final text",
    "final": "the current final transcript completes the release",
    "cancel": "cancellation closes capture without finishing",
    "stale": "a cancelled generation cannot complete a new press",
    "watchdog": "missing release interrupts capture",
    "early": "release before authorization cannot open capture later",
    "timeout": "a drain timeout yields a draft only",
    "recovery": "one device change restarts active capture",
    "lock": "system interruption shuts down capture",
    "exclusive": "only one microphone owner, even after stale cancellation",
    "meter": "silence reads zero and -20 dB reads two thirds",
}


def main():
    evidence = harness.Evidence("voice-audio", ["Physical audio, speech assets and echo cancellation on hardware"])
    result = subprocess.run(
        [harness.WIELD_BINARY, "--verify-voice-audio"],
        env={**os.environ, "WIELD_VERIFY_HEADLESS": "0", "WIELD_VERIFY_DIR": str(evidence.directory)},
        capture_output=True, text=True, timeout=15,
    )
    if evidence.check("voice", "hooked probe exits successfully", result.returncode == 0, 0, result.returncode):
        data = json.loads(result.stdout)
        for key, label in CHECKS.items():
            evidence.check("voice", label, data.get(key) is True, True, data.get(key))
        evidence.check("voice", "fixture transcript stays out of output",
                       "voice-fixture" not in result.stdout + result.stderr, "absent",
                       "present" if "voice-fixture" in result.stdout + result.stderr else "absent")
    return evidence.write()


if __name__ == "__main__":
    sys.exit(main())
