#!/usr/bin/env python3
"""Measure release builds and the headless fixture. Never drive the desktop."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import secrets
import shutil
import stat
import subprocess
import sys
import threading
import time
import uuid

import app
import bench_report as report
import harness
import mcp

OUT = harness.ROOT / "build/bench"
WEIGHTS = {".mlmodel", ".mlmodelc", ".mlpackage", ".gguf", ".safetensors",
           ".onnx", ".pt", ".pth", ".bin", ".weights"}


def output(*command):
    return harness.run(*command).stdout.strip()


def isolate_environment():
    # Direct invocation must isolate packaging, the verifier and the MCP client too.
    for key in ("WIELD_TAKE_DESKTOP", "WIELD_TEST_HOOKS", "WIELD_PACKAGE_TEST_DIR", "WIELD_ARCHS",
                "WIELD_SPARKLE_PUBLIC_KEY", "WIELD_SPARKLE_FEED_URL", "WIELD_MCP_TOKEN", "WIELD_MCP_TOKEN_FILE"):
        os.environ.pop(key, None)


def build():
    isolate_environment()
    OUT.mkdir(parents=True, exist_ok=True)
    package = OUT / "pkg"
    if OUT.resolve() != OUT or package.is_symlink():
        raise harness.Failure("expected a local build/bench directory")
    if package.exists():
        shutil.rmtree(package)
    env = dict(os.environ, WIELD_ARCHS="arm64 x86_64", WIELD_SIGN_IDENTITY="-",
               WIELD_PACKAGE_TEST_DIR=str(package))
    subprocess.run(["scripts/bundle.sh"], env=env, check=True)
    swift = ["swift", "build", "--disable-keychain", "--force-resolved-versions",
             "-c", "release", "--product", "WieldBench"]
    if os.environ.get("WIELD_SWIFT_JOBS"):
        swift.extend(["-j", os.environ["WIELD_SWIFT_JOBS"]])
    subprocess.run(swift, check=True)
    subprocess.run(["scripts/verify/build.sh"], check=True)
    return Path(output(*swift, "--show-bin-path")) / "WieldBench"


def bundle():
    pins = json.loads((harness.ROOT / "Package.resolved").read_text())["pins"]
    if [p["identity"] for p in pins] != ["sparkle"]:
        raise harness.Failure("expected only Sparkle in Package.resolved")
    root = OUT / "pkg/Wield.app"
    binary = root / "Contents/MacOS/Wield"
    framework = root / "Contents/Frameworks/Sparkle.framework"
    total = sparkle = weights = 0
    for path in root.rglob("*"):
        if path.is_symlink() or not path.is_file():
            continue
        size = path.stat().st_size
        total += size
        if framework in path.parents:
            sparkle += size
        if any(Path(part).suffix.lower() in WEIGHTS for part in path.relative_to(root).parts):
            weights += size
    if weights:
        raise harness.Failure(f"found {weights} B of bundled model weights")
    info = output("lipo", "-detailed_info", binary)
    sizes = dict(re.findall(r"^architecture (\w+)\n(?:[ \t]+.*\n)*?[ \t]+size (\d+)$", info, re.M))
    if set(sizes) != {"arm64", "x86_64"}:
        raise harness.Failure(f"expected a universal executable: {info}")
    return {"Universal Wield.app": [total], "Universal executable": [binary.stat().st_size],
            "arm64 slice": [int(sizes["arm64"])], "x86_64 slice": [int(sizes["x86_64"])],
            "Sparkle.framework": [sparkle], "Model download (bundled weights)": [weights]}


def measure(operation, warmups, count):
    samples = []
    for index in range(warmups + count):
        start = time.monotonic_ns()
        operation()
        if index >= warmups:
            samples.append((time.monotonic_ns() - start) / 1_000_000)
    return samples


def rss(pid, settle):
    time.sleep(settle)
    return [int(output("ps", "-o", "rss=", "-p", pid)) / 1024 for _ in range(3)]


def cycles(run):
    wield = run.wield

    def expect(description, predicate):
        met, state = wield.wait(predicate)
        if not met or state["windowsInView"] or not run.in_front(state):
            raise harness.Failure(f"headless fixture failed at {description}")

    controls = ("label", "button", "plain", "password")
    for index in range(23):
        control = controls[index % len(controls)]
        x, y = run.point(control)
        # Starting point mode triggers one hover at the simulated pointer.
        wield.move(x, y)
        wield.shortcut("point")
        expect(control, lambda s: s["pointMode"]["active"]
               and app.close(s["pointMode"]["outline"], run.frame(control)))
        wield.click(x, y)
        expect("input focus", lambda s: s["panel"]["open"] and s["panel"]["inputFocused"])
        wield.key("escape")
        expect("close", lambda s: not s["panel"]["open"] and not s["pointMode"]["active"])


def timings(session):
    pid = session["pids"]["WieldVerify"]
    predicate = f'subsystem == "com.airshiplabs.wield" AND category == "timing" AND processID == {pid}'
    log = output("/usr/bin/log", "show", "--start", session["started"], "--style", "compact",
                 "--predicate", predicate)
    # click() synthesizes extra mouse moves. Take the first hover after each overlay.
    rows = []
    for name, value in re.findall(r"(hotkey-to-overlay|hover-read|click-to-input) ([\d.]+) ms", log):
        if name == "hotkey-to-overlay":
            rows.append({})
        if rows:
            rows[-1].setdefault(name, float(value))
    if len(rows) != 23 or any(len(row) != 3 for row in rows):
        counts = {name: sum(name in row for row in rows)
                  for name in ("hotkey-to-overlay", "hover-read", "click-to-input")}
        raise harness.Failure(f"expected 23 complete UI cycles, saw {len(rows)} rows: {counts}")
    return {name: [row[name] for row in rows[3:]] for name in rows[0]}


def workload(session, env):
    run = app.Run(None, session)
    if not session["headless"] or run.screen_recording:
        raise harness.Failure("expected a headless session without screen recording")
    if not run.wield.state()["accessibility"]:
        raise harness.Failure("Accessibility is off for WieldVerify")
    pid = session["pids"]["WieldVerify"]
    samples = {"Cold launch": [session["launchMS"]], "Idle RSS": rss(pid, 3)}

    def check_background():
        state = run.wield.state()
        if state["windowsInView"] or not run.in_front(state):
            raise harness.Failure("MCP fixture left the background")

    check_background()
    with mcp.Client(env) as client:
        client.initialize()

        def look():
            view = client.look(max_elements=250)
            if view["app"] != mcp.APP or not view["elements"]:
                raise harness.Failure("expected controls from WieldFixture")

        samples["MCP ping"] = measure(lambda: client.rpc("ping"), 3, 20)
        samples["MCP look"] = measure(look, 3, 20)
    check_background()
    with app.Watch(run) as watch:
        cycles(run)
    if watch.seen or not watch.samples:
        raise harness.Failure(f"headless isolation check failed: {sorted(watch.seen)}")
    samples["Post-workload RSS"] = rss(pid, 2)
    samples.update(timings(session))
    return samples


def fixture():
    isolate_environment()
    if not harness.headless():
        raise harness.Failure("benchmarks require headless mode")
    suffix = str(uuid.uuid4())
    mcp.ROOT.mkdir(mode=0o700, parents=True, exist_ok=True)
    parent = mcp.ROOT.lstat()
    if not stat.S_ISDIR(parent.st_mode) or parent.st_uid != os.geteuid() or parent.st_mode & 0o022:
        raise harness.Failure("expected an owner-controlled Wield directory")
    directory = mcp.ROOT / ("v-" + suffix[:12])
    directory.mkdir(mode=0o700)
    try:
        token = secrets.token_hex(16)
        env = dict(os.environ, WIELD_VERIFY_MCP=suffix, WIELD_MCP_TOKEN=token)

        def offline():
            result = subprocess.run(mcp.CLI, env=env, input=mcp.request("initialize", mcp.INITIALIZE),
                                    stdout=subprocess.PIPE, timeout=3, check=True)
            reply = json.loads(result.stdout)
            if reply["id"] != 1 or reply["error"]["message"] != "Wield is not running":
                raise harness.Failure("expected an offline error")

        latencies = measure(offline, 1, 3)
        agent = {"id": "bench", "token_hash": hashlib.sha256(token.encode()).hexdigest(),
                 "apps": [mcp.APP], "read_only": True}
        mcp.private(directory / "agents.json", json.dumps([agent]))
        session, lock = harness.up(mcp=suffix)
        with lock:
            try:
                return {"MCP offline": latencies, **workload(session, env)}
            finally:
                harness.down()
    finally:
        shutil.rmtree(directory)


def vision():
    env = dict(os.environ, WIELD_VERIFY_HEADLESS="0")
    return json.loads(subprocess.check_output([harness.WIELD_BINARY, "--bench-vision"], env=env, timeout=60))


def main():
    parser = argparse.ArgumentParser(prog="scripts/bench.sh", description=__doc__)
    parser.add_argument("--write-results", action="store_true",
                        help="publish a passing clean-tree run to bench/results/RESULTS.md")
    args = parser.parse_args()
    os.chdir(harness.ROOT)
    loads = []

    def check_load():
        loads.append(os.getloadavg()[0])
        if args.write_results and max(loads) >= 15:
            raise harness.Failure(f"one-minute load {max(loads):.2f} must be below 15 to record")

    check_load()
    commit = harness.git("rev-parse", "HEAD")
    tree = harness.Evidence.working_tree()
    if args.write_results and tree != "clean":
        raise harness.Failure("commit the code before recording results")
    runner = build()
    samples = bundle()
    if args.write_results:
        # Let compilation load settle before starting the measurement window.
        deadline = time.monotonic() + 120
        while os.getloadavg()[0] >= 15:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                break
            time.sleep(min(1, remaining))
    loads.clear()  # The preflight sample precedes compilation.
    check_load()
    done = threading.Event()

    def monitor():
        while not done.wait(1):
            loads.append(os.getloadavg()[0])

    monitor_thread = threading.Thread(target=monitor)
    monitor_thread.start()
    try:
        samples.update(json.loads(output(runner)))
        samples.update(vision())
        samples.update(fixture())
    finally:
        done.set()
        monitor_thread.join()
    check_load()
    facts = {"Chip": output("sysctl", "-n", "machdep.cpu.brand_string"),
             "Memory": f'{int(output("sysctl", "-n", "hw.memsize")) / 2**30:g} GiB',
             "macOS": platform.mac_ver()[0], "Swift": output("swift", "--version").splitlines()[0],
             "Commit": commit, "Peak one-minute load": str(max(loads))}
    metrics = {key: report.summarize(key, samples[key]) for key in report.METRICS}
    errors = report.violations(metrics)
    data = dict(environment=facts, tree=tree, metrics=metrics, samples=samples, failures=errors)
    (OUT / "results.json").write_text(json.dumps(data, indent=2, sort_keys=True, allow_nan=False) + "\n")
    text = report.markdown(facts, metrics)
    print(text)
    if errors:
        raise harness.Failure("\n".join(errors))
    if args.write_results:
        if harness.git("rev-parse", "HEAD") != commit or harness.Evidence.working_tree() != "clean":
            raise harness.Failure("source changed during measurement")
        report.validate_report(text)
        report.REPORT.parent.mkdir(parents=True, exist_ok=True)
        report.REPORT.write_text(text)


if __name__ == "__main__":
    try:
        main()
    except (harness.Failure, subprocess.SubprocessError, OSError) as error:
        sys.exit(f"bench: {error}")
