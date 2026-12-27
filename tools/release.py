"""Cut a release: verify, build, tag, publish, attach the artefacts.

The build needs the Connect IQ SDK and the signing key, so it happens HERE and never in CI - a runner must
never hold the key. CI still guards the repo (history secret scan, lint, generator determinism).

    python tools/release.py --dry-run          # everything except the tag and the publish
    python tools/release.py --version v0.1.0

Refuses on: a dirty tree, ANY DevData fixture set (PREVIEW, EVENT, SEASON, the probes), an existing tag, or a repo with no remote.
"""

import argparse
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DEVDATA = os.path.join(ROOT, "ciq", "source", "DevData.mc")
RELEASE = os.path.join(ROOT, "release")


def run(cmd, **kw):
    print("$ " + " ".join(cmd))
    return subprocess.run(cmd, cwd=ROOT, text=True, **kw)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", help="tag to create, e.g. v0.1.0")
    ap.add_argument("--dry-run", action="store_true")
    a = ap.parse_args()

    dirty = subprocess.run(
        ["git", "status", "--porcelain"], cwd=ROOT, capture_output=True, text=True
    ).stdout.strip()
    if dirty and not a.dry_run:
        sys.exit("working tree is dirty - commit first:\n" + dirty)

    sys.path.insert(0, HERE)
    from make import fixture_flags, release_refusals

    bad = release_refusals(fixture_flags())
    if bad:
        sys.exit(
            "DevData fixtures are set - a release must read the watch, not a fixture: "
            + "; ".join(bad)
        )

    if (
        subprocess.run(["git", "remote"], cwd=ROOT, capture_output=True, text=True).stdout.strip()
        == ""
    ):
        sys.exit(
            "no git remote - create the repository first (gh repo create ... --source . --push)"
        )

    if run(["python", os.path.join(HERE, "make.py"), "build", "--release"]).returncode != 0:
        sys.exit("release build failed")

    assets = [os.path.join(RELEASE, n) for n in ("WoodlandXmas.prg", "WoodlandXmas.iq")]
    for p in assets:
        if not os.path.exists(p):
            sys.exit("missing artefact: " + p)
        print("%-40s %6.1f KB" % (os.path.basename(p), os.path.getsize(p) / 1024))

    if a.dry_run:
        print(
            "\ndry run: would tag %s and publish the two assets above" % (a.version or "<version>")
        )
        return 0

    if not a.version or not re.fullmatch(r"v\d+\.\d+\.\d+", a.version):
        sys.exit("--version must look like v0.1.0")

    tag_exists = subprocess.run(
        ["git", "tag", "-l", a.version], cwd=ROOT, capture_output=True, text=True
    ).stdout.strip()
    if tag_exists:
        sys.exit("tag %s already exists" % a.version)

    run(["git", "tag", "-a", a.version, "-m", "WoodlandXmas " + a.version])
    run(["git", "push", "origin", "HEAD", "--follow-tags"])

    notes = (
        subprocess.run(
            ["git", "log", "--oneline", "--no-decorate", "HEAD"],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        .stdout.strip()
        .splitlines()
    )
    body = "\n".join("- " + n for n in notes[:40])
    body += (
        "\n\n## Install\n\n"
        "1. Connect the watch by USB - it appears as a drive with a `GARMIN\\APPS` folder.\n"
        "2. Copy `WoodlandXmas.prg` into `GARMIN\\APPS`.\n"
        "3. Pick **WoodlandXmas** from the watch's app list (or set it as the watch face).\n\n"
        "`WoodlandXmas.iq` is the store-style bundle of the same build.\n"
    )
    r = run(
        ["gh", "release", "create", a.version]
        + assets
        + ["--title", "WoodlandXmas " + a.version, "--notes", body]
    )
    if r.returncode != 0:
        sys.exit("gh release create failed")
    print("\nreleased", a.version)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
