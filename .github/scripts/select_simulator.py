#!/usr/bin/env python3
"""Select the best available iPhone simulator for CI, preferring standard non-suffixed iOS runtimes."""

import json
import re
import subprocess
import sys

RUNTIME_PATTERN = re.compile(
    r"SimRuntime\.iOS-(\d+)-(\d+)(?:-(.+))?$"
)


def parse_runtime_key(runtime_id: str) -> tuple[int, int, int] | None:
    """Return a sort key for iOS 26+ runtimes, prioritizing standard non-suffixed runtimes."""
    match = RUNTIME_PATTERN.search(runtime_id)
    if not match:
        return None
    major = int(match.group(1))
    minor = int(match.group(2))
    if major < 26:
        return None
    is_standard = 1 if match.group(3) is None else 0
    return (is_standard, major, minor)


def main() -> int:
    raw = subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "available", "-j"],
        text=True,
    )
    devices_by_runtime = json.loads(raw).get("devices", {})

    ios_runtimes = []
    for rt, devs in devices_by_runtime.items():
        if "iOS" not in rt:
            continue
        key = parse_runtime_key(rt)
        if key is not None:
            ios_runtimes.append((key, rt, devs))
    ios_runtimes.sort(key=lambda item: item[0], reverse=True)

    for _, runtime_id, devs in ios_runtimes:
        iphones = [
            dev for dev in devs
            if "iPhone" in dev.get("name", "") and dev.get("isAvailable", False)
        ]
        iphones.sort(key=lambda dev: dev.get("name", ""), reverse=True)
        if iphones:
            chosen = iphones[0]
            print(
                f"Selected simulator: {chosen['name']} ({chosen['udid']}) [{runtime_id}]",
                file=sys.stderr,
            )
            print(chosen["udid"])
            return 0

    print("::error::No available iPhone simulator found for iOS 26 or iOS 27.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())

