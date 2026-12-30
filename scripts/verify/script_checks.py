"""Shell helpers and checks for the desktop lock shared by verification scripts."""

import os
import signal
import subprocess

import harness

SCRIPTS = harness.ROOT / "scripts"


def sh(*command, cwd=None, stdin=None):
    done = subprocess.run([str(part) for part in command], cwd=cwd, input=stdin, capture_output=True, text=True)
    return done.returncode, done.stdout.strip(), done.stderr.strip()


def shown(result):
    status, out, err = result
    return "exit %d\nstdout: %s\nstderr: %s" % (status, out or "(empty)", err or "(empty)")


def desktop_permit(evidence, directory):
    directory.mkdir(parents=True)
    marker = directory / "ran"
    environment = {key: value for key, value in os.environ.items() if key != harness.DESKTOP_PERMIT}
    result = subprocess.run(
        [SCRIPTS / "verify/with-desktop", "--lock", directory / "lock", "touch", marker],
        env=environment, capture_output=True, text=True,
    )
    evidence.check(
        "desktop-permit", "without WIELD_TAKE_DESKTOP=1 nothing runs, whichever lock file is named",
        result.returncode == 2 and not marker.exists() and "does not run here" in result.stderr,
        "exit 2, the command not run, and the reason on stderr",
        "exit %d, command ran=%s: %s" % (result.returncode, marker.exists(), result.stderr.strip()),
    )


def desktop_lock(evidence, directory):
    name = "desktop-lock"
    directory.mkdir(parents=True)
    lock, log = directory / "lock", directory / "log"
    with_desktop = [
        "env", "%s=1" % harness.DESKTOP_PERMIT, str(SCRIPTS / "verify/with-desktop"), "--lock", str(lock),
    ]

    step = 'echo "start $0" >> "$1"; sleep 0.5; echo "end $0" >> "$1"'
    runs = [
        subprocess.Popen(with_desktop + ["sh", "-c", step, label, str(log)], stderr=subprocess.DEVNULL)
        for label in "abc"
    ]
    statuses = [run.wait() for run in runs]
    lines = log.read_text().splitlines()
    turns = list(zip(lines[0::2], lines[1::2]))
    evidence.check(
        name, "three runs started together hold the lock one at a time",
        statuses == [0, 0, 0]
        and sorted(turns) == [("start %s" % label, "end %s" % label) for label in "abc"],
        "each start followed by its own end, three times, all exit 0",
        "exits %s, order: %s" % (statuses, ", ".join(lines)),
    )

    holder = subprocess.Popen(with_desktop + ["sleep", "30"], start_new_session=True)
    try:
        harness.wait_for("the holder to take the lock", lambda: "sleep in" in lock.read_text())
        result = sh(*with_desktop, "--wait", "0.5", "true")
        evidence.check(
            name, "a run that waits too long exits 2 and names the holder",
            result[0] == 2 and "sleep in %s (pid %d" % (harness.ROOT, holder.pid) in result[2],
            "exit 2, stderr naming sleep in %s (pid %d" % (harness.ROOT, holder.pid), shown(result),
        )
    finally:
        os.killpg(holder.pid, signal.SIGKILL)
        holder.wait()
    result = sh(*with_desktop, "--wait", "0", "true")
    evidence.check(name, "a killed holder leaves the lock free", result[0] == 0, "exit 0 with no wait", shown(result))

    result = sh(*with_desktop, "sh", "-c", "exit 7")
    evidence.check(name, "the command's exit status is passed on", result[0] == 7, "exit 7", shown(result))

    driver = "exec scripts/verify/with-desktop "
    evidence.check(
        name, "scripts/e2e.sh starts its driver through with-desktop",
        driver in (SCRIPTS / "e2e.sh").read_text(), "a line starting %s" % driver.strip(),
        [line for line in (SCRIPTS / "e2e.sh").read_text().splitlines() if line.startswith("exec")],
    )
