#!/usr/bin/env python3
"""Fails the build if an app's Android download is too big.

Usage: check_size.py APP AAB   (needs bundletool; set BUNDLETOOL to the jar path)
"""
import json
import os
import pathlib
import subprocess
import sys
import tempfile

# Hard limits in bytes. AGENTS.md sets one for the Client app only.
LIMITS = {"client": 25 * 1000 * 1000}
MAX_GROWTH = 0.10
BASELINE = pathlib.Path(__file__).with_name("size_baseline.json")


def evaluate(app, size, baseline):
    """Returns the list of budget failures."""
    failures = []
    limit = LIMITS.get(app)
    if limit and size > limit:
        failures.append(f"{app}: {size} bytes is over the {limit} byte limit")
    if baseline and size > baseline * (1 + MAX_GROWTH):
        failures.append(f"{app}: {size} bytes is more than 10% above the baseline of {baseline}")
    return failures


def download_size(aab):
    """Largest download across the device variants in the bundle."""
    tool = ["java", "-jar", os.environ["BUNDLETOOL"]]
    with tempfile.TemporaryDirectory() as tmp:
        apks = os.path.join(tmp, "app.apks")
        subprocess.run(tool + ["build-apks", f"--bundle={aab}", f"--output={apks}"], check=True)
        out = subprocess.run(
            tool + ["get-size", "total", f"--apks={apks}"],
            check=True, capture_output=True, text=True,
        ).stdout
    # Output is a "MIN,MAX" header followed by the two numbers.
    return int(out.strip().splitlines()[-1].split(",")[-1])


def main():
    app, aab = sys.argv[1:]
    size = download_size(aab)
    baseline = json.loads(BASELINE.read_text()).get(app)
    print(f"{app}: download size {size} bytes, baseline {baseline}")
    if not baseline:
        print(f"::warning::No size baseline for {app}. Add {size} to tool/size_baseline.json.")
    failures = evaluate(app, size, baseline)
    for failure in failures:
        print(f"::error::{failure}")
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
