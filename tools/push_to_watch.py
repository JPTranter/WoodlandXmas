"""Copy the built watch face onto a connected Garmin watch.

    python tools/push_to_watch.py            # find the watch and install
    python tools/push_to_watch.py --check    # only report whether a watch is mounted

The watch mounts as a USB drive with a GARMIN folder; the face goes into GARMIN\\APPS.
Nothing is written unless the folder exists, so a stray drive with a GARMIN folder on it
cannot be damaged by a typo.
"""

import argparse
import hashlib
import os
import shutil
import string
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_PRG = os.path.join(ROOT, "release", "LcdReadouts.prg")


def find_watch():
    found = []
    for letter in string.ascii_uppercase[3:]:
        base = "%s:\\" % letter
        if not os.path.exists(base):
            continue
        apps = os.path.join(base, "GARMIN", "APPS")
        if os.path.isdir(apps):
            found.append((base, apps))
    return found


def digest(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument(
        "--prg",
        default=DEFAULT_PRG,
        help="build to install (default: release/LcdReadouts.prg). Use it to install the "
        "hue probe (ciq/out/HueProbe.prg) without replacing the face.",
    )
    args = ap.parse_args()
    prg = os.path.abspath(args.prg)

    watches = find_watch()
    if not watches:
        print("no watch mounted: no drive has a GARMIN\\APPS folder")
        return 2

    if not os.path.exists(prg):
        print("missing build:", prg)
        return 3

    for base, apps in watches:
        print("watch found at", base)
        if args.check:
            continue
        target = os.path.join(apps, os.path.basename(prg))
        shutil.copy2(prg, target)
        ok = digest(prg) == digest(target)
        print("  copied to", target)
        print(
            "  size %d bytes, checksum %s"
            % (os.path.getsize(target), "matches" if ok else "MISMATCH")
        )
        if not ok:
            return 4
    return 0


if __name__ == "__main__":
    sys.exit(main())
