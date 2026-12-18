#!/usr/bin/env python3
"""Collect and validate ABI-specific APKs produced by the Android build."""

import argparse
import json
from pathlib import Path
import shutil
from zipfile import ZipFile

ABIS = ("armeabi-v7a", "arm64-v8a", "x86", "x86_64")
REQUIRED_LIBRARIES = (
    "libApplicationMain.so",
    "liblime.so",
    "libvlc.so",
    "libc++_shared.so",
)


def collect(source: Path, destination, expected) -> None:
    metadata = json.loads((source / "output-metadata.json").read_text(encoding="utf-8"))
    outputs = {}
    for entry in metadata.get("elements", []):
        filters = [
            item["value"]
            for item in entry.get("filters", [])
            if item.get("filterType") == "ABI"
        ]
        if not filters:
            continue
        if len(filters) != 1 or filters[0] in outputs:
            raise ValueError(f"Invalid or duplicate ABI filters: {filters}")
        abi = filters[0]
        apk = source / entry["outputFile"]
        if abi not in ABIS or not apk.is_file() or apk.stat().st_size == 0:
            raise ValueError(f"Invalid APK for {abi}: {apk}")
        with ZipFile(apk) as archive:
            files = set(archive.namelist())
            native_abis = {
                part.split("/")[1]
                for part in files
                if part.startswith("lib/") and part.endswith(".so")
            }
            missing = [
                name for name in REQUIRED_LIBRARIES if f"lib/{abi}/{name}" not in files
            ]
            if native_abis != {abi} or missing or "AndroidManifest.xml" not in files:
                raise ValueError(
                    f"Invalid native libraries in {apk}: ABIs={sorted(native_abis)}, missing={missing}"
                )
        outputs[abi] = apk

    if set(outputs) != expected:
        raise ValueError(f"Expected ABIs {sorted(expected)}, found {sorted(outputs)}")

    if destination is not None:
        destination.mkdir(parents=True, exist_ok=True)
    for abi in ABIS:
        if abi in outputs:
            target = outputs[abi]
            if destination is not None:
                target = destination / f"FNF-PlusEngine-android-{abi}.apk"
                shutil.copy2(outputs[abi], target)
            print(f"{abi}: {target} ({target.stat().st_size} bytes)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "source",
        type=Path,
        help="Gradle APK output directory containing output-metadata.json",
    )
    parser.add_argument(
        "destination",
        type=Path,
        nargs="?",
        help="Destination directory for the named APKs",
    )
    parser.add_argument("--abis", nargs="+", choices=ABIS, default=list(ABIS))
    parser.add_argument(
        "--verify-only", action="store_true", help="Validate without copying the APKs"
    )
    args = parser.parse_args()
    if args.destination is None and not args.verify_only:
        parser.error("destination is required unless --verify-only is set")
    collect(args.source, None if args.verify_only else args.destination, set(args.abis))
