#!/usr/bin/env python3
"""Offline verification of the optimized sheng macOS build outputs.

Run on the macOS runner, after build-macos.sh, before any artifact is uploaded.
It never touches the device and never executes fastboot.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import struct
from pathlib import Path


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(8 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", required=True, type=Path, help="sheng_macos output directory")
    parser.add_argument("--capacity-bytes", required=True, type=int)
    parser.add_argument("--data-gib", required=True, type=int)
    parser.add_argument("--boot-max-bytes", required=True, type=int)
    parser.add_argument("--root-storage", choices=("true", "false"), default="true")
    parser.add_argument("--skip-image-hash", action="store_true")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    target = args.target.resolve()
    failures: list[str] = []

    def check(condition: bool, message: str) -> None:
        print(("PASS: " if condition else "FAIL: ") + message)
        if not condition:
            failures.append(message)

    boot = target / "boot/boot.img"
    check(boot.is_file(), "boot.img exists")
    if boot.is_file():
        check(0 < boot.stat().st_size <= args.boot_max_bytes,
              f"boot.img size {boot.stat().st_size} <= boot_b limit {args.boot_max_bytes}")

    command = target / "tree/build/sheng-source-storage/NativeUfs.command.json"
    compiled_for_linux = False
    if command.is_file():
        compiled_for_linux = '-DUNIXNU_SHENG_ROOT_PARTITION="linux"' in command.read_text()
    check(compiled_for_linux, "UFS driver compiled with linux GPT target")

    manifest = target / "package.manifest.json"
    check(manifest.is_file(), "package.manifest.json exists")

    seed = target / "runtime/data.dbr"
    if seed.is_file():
        with seed.open("rb") as handle:
            header = handle.read(32)
        if len(header) >= 32:
            magic, version, page_bytes, logical_bytes, _ = struct.unpack("<8sIIQQ", header)
            check(
                (magic, version, page_bytes, logical_bytes)
                == (b"DBRDISK1", 1, 4096, args.data_gib << 30),
                f"Data seed describes {args.data_gib} GiB",
            )
    else:
        check(False, "data.dbr exists")

    if args.root_storage == "true":
        report = target / "userdata/unixnu-root.json"
        image = target / "userdata/unixnu-root.img"
        check(report.is_file(), "unixnu-root.json exists")
        if report.is_file():
            root = json.loads(report.read_text())
            check(root.get("target_partition") == "linux", "root image targets linux")
            check(root.get("userdata_bytes") == args.capacity_bytes,
                  f"root image capacity matches {args.capacity_bytes}")
            required = root.get("storage_required_bytes", 0)
            check(0 < required <= args.capacity_bytes,
                  f"root + Data + diagnostics fit in {args.capacity_bytes} bytes")
            check(root.get("image_bytes", 0) > 0, "root image has nonzero size")
            if not args.skip_image_hash:
                check(image.is_file(), "unixnu-root.img exists")
                if image.is_file():
                    check(image.stat().st_size == root.get("image_bytes"),
                          "root image file size matches manifest")
                    check(sha256(image) == root.get("image_sha256"),
                          "root image SHA-256 matches manifest")
    else:
        print("SKIP: root storage build was disabled")

    if failures:
        raise SystemExit(f"{len(failures)} verification check(s) failed")
    print("All offline verification checks passed.")


if __name__ == "__main__":
    main()
