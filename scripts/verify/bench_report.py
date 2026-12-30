"""The same sample counts, units and strict limits drive recording and verification."""

import math
import re
from statistics import median

import harness

REPORT = harness.ROOT / "bench/results/RESULTS.md"
FIELDS = ("Chip", "Memory", "macOS", "Swift", "Commit", "Peak one-minute load")
# name: (unit, samples, exclusive upper bounds)
METRICS = {
    "Universal Wield.app": ("B", 1, {"max": 25_000_000}),
    "Universal executable": ("B", 1, {}),
    "arm64 slice": ("B", 1, {}),
    "x86_64 slice": ("B", 1, {}),
    "Sparkle.framework": ("B", 1, {}),
    "Model download (bundled weights)": ("B", 1, {"max": 1}),
    "RuleRouter": ("ms", 5000, {"p50": 0.10, "p99": 1.00}),
    "MCPProtocol": ("ms", 2000, {"p50": 0.50, "p99": 2.00}),
    "Cold launch": ("ms", 1, {}),
    "MCP ping": ("ms", 20, {"p50": 5}),
    "MCP look": ("ms", 20, {"p50": 80}),
    "MCP offline": ("ms", 3, {"max": 500}),
    "hotkey-to-overlay": ("ms", 20, {"p50": 50}),
    "hover-read": ("ms", 20, {"p50": 50}),
    "click-to-input": ("ms", 20, {"p50": 100}),
    "Vision OCR": ("ms", 10, {"p50": 350}),
    "Mask + marks + OCR": ("ms", 10, {"p50": 500}),
    "Idle RSS": ("MiB", 3, {"p50": 80}),
    "Post-workload RSS": ("MiB", 3, {"p50": 140}),
}
STATS = ("p50", "p95", "p99", "max")


def summarize(name, values):
    unit, count, _ = METRICS[name]
    ordered = sorted(values)
    if len(ordered) != count or not all(math.isfinite(v) and v >= 0 for v in ordered):
        raise harness.Failure(f"{name}: expected {count} finite samples")
    if ordered[0] == 0 and not name.startswith("Model download"):
        raise harness.Failure(f"{name}: zero measurement")
    return dict(unit=unit, samples=count, p50=median(ordered), p95=ordered[math.ceil(.95 * count) - 1],
                p99=ordered[math.ceil(.99 * count) - 1], max=ordered[-1])


def violations(metrics):
    return [f"{name} {stat} {metrics[name][stat]} {unit} must be < {limit}"
            for name, (unit, _, limits) in METRICS.items()
            for stat, limit in limits.items() if metrics[name][stat] >= limit]


def markdown(facts, metrics):
    lines = ["# Wield benchmarks", "", "Reproduce: `make bench`. Refresh this report with `make bench WRITE_RESULTS=1`.",
             "", "| Environment | Value |", "| --- | --- |"]
    lines.extend(f"| {key} | {facts[key]} |" for key in FIELDS)
    lines.extend(["", "| Metric | Unit | Samples | p50 | p95 | p99 | Max | Budget |",
                  "| --- | --- | ---: | ---: | ---: | ---: | ---: | --- |"])
    for name, (unit, count, limits) in METRICS.items():
        row = metrics[name]
        values = " | ".join(str(row[key]) if unit == "B" else f"{row[key]:.6f}" for key in STATS)
        budget = ", ".join(f"{key} < {limit}" for key, limit in limits.items()) or "—"
        lines.append(f"| {name} | {unit} | {count} | {values} | {budget} |")
    lines.extend(["", "## Method", "",
                  "Release builds. Bundle sizes count regular files once, excluding symlinks. "
                  "Model download counts bundled weight files. Sparkle is the only package dependency.",
                  "", "RuleRouter cycles through 20 utterances with 100 apps, 120 menu items and 50 UI titles "
                  "after 500 warmups. MCPProtocol measures JSON-RPC with 250 labeled elements, a policy "
                  "decision and a temporary audit write after 200 warmups.",
                  "", "UI, socket and memory measurements use headless WieldVerify and WieldFixture. "
                  "Cold launch measures a new process from open to the first state reply, polled every 100 ms. "
                  "RSS uses three readings after 3 s idle and 2 s after the workload. The persistent client "
                  "requests up to 250 elements. Offline measures a fresh CLI process per request.",
                  "", "UI timings use Wield’s internal stopwatches across four fixture controls. "
                  "Click-to-input excludes screen recording and model inference. UI and socket timings "
                  "discard three warmups, offline discards one. Vision uses fast recognition on a 1440×900 "
                  "CoreText image with 24 lines, 20 controls and one masked field after two warmups.",
                  "", "p50 is the median. p95 and p99 use nearest rank. Limits apply before rounding.", ""])
    return "\n".join(lines)


def validate_report(text):
    if re.search(r"\b(TBD|TODO|NaN|inf)\b", text, re.I):
        raise harness.Failure("placeholder in benchmark report")
    facts = dict(re.findall(r"^\| ([^|\n]+) \| ([^|\n]+) \|$", text, re.M))
    if not re.fullmatch("[0-9a-f]{40}", facts["Commit"]) or not 0 <= float(facts["Peak one-minute load"]) < 15:
        raise harness.Failure("missing commit or excessive load")
    metrics = {}
    for line in text.splitlines():
        cells = line.strip("| ").split(" | ")
        if cells[0] in METRICS:
            name, unit, count, *stats, _ = cells
            values = list(map(int if unit == "B" else float, stats))
            if len(values) != 4 or values != sorted(values) or not all(math.isfinite(v) for v in values):
                raise harness.Failure(f"{name}: invalid statistics")
            if values[0] <= 0 and not (name.startswith("Model download") and values == [0] * 4):
                raise harness.Failure(f"{name}: missing measurement")
            metrics[name] = dict(zip(STATS, values))
    if text != markdown(facts, metrics) or violations(metrics):
        raise harness.Failure("invalid report structure or budget breach")
