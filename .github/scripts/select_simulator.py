#!/usr/bin/env python3
"""Select the best available iPhone simulator for CI, preferring standard non-suffixed iOS runtimes."""

import json
import re
import subprocess
import sys

RUNTIME_PATTERN = re.compile(
    r"SimRuntime\.iOS-(\d+)-(\d+)(?:-(.+))?$"
)


def parse_runtime_key(runtime_id: str) -> tuple[int, int, int, int]:
    """Return a sort key prioritizing iOS 26+ standard runtimes over suffixed/beta ones."""
    match = RUNTIME_PATTERN.search(runtime_id)
    if not match:
        return (0, 0, 0, 0)
    major = int(match.group(1))
    minor = int(match.group(2))
    is_standard = 1 if match.group(3) is None else 0
    is_modern = 1 if major >= 26 else 0
    return (is_modern, is_standard, major, minor)


def main() -> int:
    raw = subprocess.check_output(
        ["xcrun", "simctl", "list", "devices", "available", "-j"],
        text=True,
    )
    devices_by_runtime = json.loads(raw).get("devices", {})

    ios_runtimes = [
        (parse_runtime_key(rt), rt, devs)
        for rt, devs in devices_by_runtime.items()
        if "iOS" in rt
    ]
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

