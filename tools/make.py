"""The repeat-operation driver for the LCD Readouts face.

Every step of the template-match loop used to be typed by hand - four generators, a monkeyc build, a
simulator push, a window capture, and then a dozen ad-hoc numpy probes. This is that loop in one
command, so a change is made, measured and judged the same way every time.

    python tools/make.py assets          # regenerate every drawable/font from the template
    python tools/make.py build           # build for the simulator
    python tools/make.py build --device venusq2 --release
    python tools/make.py sim             # build, push to the simulator, capture the panel
    python tools/make.py verify          # measure the current capture against the template
    python tools/make.py review          # ask the vision model to compare the two
    python tools/make.py push            # copy release/WoodlandXmas.prg to a connected watch

`verify` is the one that matters: it prints the same measurements the design decisions were made on,
so a regression shows up as a number rather than an impression.
"""

import argparse
import glob
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CIQ = os.path.join(ROOT, "ciq")
GEN = os.path.join(ROOT, "gen")
TEMPLATE = os.path.join(ROOT, "docs", "design", "woodfloor_panel_2.png")
CAPTURE = os.path.join(ROOT, "out", "verify.png")
DEVICE_SIM = "venusq2m"
DEVICE_WATCH = "venusq2"

# every generator that writes into ciq/resources, in dependency order
GENERATORS = []  # no generators yet: assets arrive as PNG drawables from the design panel


def find_sdk():
    pats = [
        os.path.join(
            os.environ.get("APPDATA", ""),
            "Garmin",
            "ConnectIQ",
            "Sdks",
            "connectiq-sdk-*",
            "bin",
            "monkeyc.bat",
        ),
        os.path.join(
            os.path.expanduser("~"),
            ".Garmin",
            "ConnectIQ",
            "Sdks",
            "connectiq-sdk-*",
            "bin",
            "monkeyc.bat",
        ),
    ]
    for p in pats:
        hits = sorted(glob.glob(p))
        if hits:
            return os.path.dirname(os.path.dirname(hits[-1]))
    raise SystemExit("no Connect IQ SDK found under %APPDATA%/Garmin/ConnectIQ/Sdks")


#: DevData constants that must sit at their derive-from-reality value in a release build. PREVIEW is the
#: fixture date; EVENT and SEASON force a plate; the rest are probes.
RELEASE_FIXTURES = {
    "PREVIEW": "false",
    "PROBE": "false",
    "CYCLE_BG": "false",
    "MEMPROBE": "false",
    "SEASON": "-1",
    "EVENT": "-1",
}


def fixture_flags():
    """{name: value} for every DevData constant, read straight out of DevData.mc.

    A release build must not carry ANY fixture: a forced EVENT or SEASON compiles a plate choice into the
    binary that then ignores the date forever, and this gate used to check only PREVIEW, so a build made
    with EVENT = 2 (the on-watch captures of the southern plates) shipped as a face that always wore Easter.
    """
    path = os.path.join(CIQ, "source", "DevData.mc")
    found = {}
    for line in open(path, encoding="utf-8"):
        m = re.match(r"\s*const\s+([A-Z0-9_]+)\s*=\s*([^;]+);", line)
        if m:
            found[m.group(1)] = m.group(2).strip()
    missing = sorted(k for k in RELEASE_FIXTURES if k not in found)
    if missing:
        raise SystemExit("DevData.mc has no " + ", ".join(missing))
    return found


def release_refusals(flags):
    """The DevData lines that must change before this tree may be released (empty when it may)."""
    return [
        "%s = %s (must be %s)" % (k, flags[k], want)
        for k, want in RELEASE_FIXTURES.items()
        if flags[k] != want
    ]


def run(cmd, cwd=None):
    print("$ %s" % " ".join(cmd))
    subprocess.run(cmd, cwd=cwd, check=True)


def cmd_assets(args):
    for g in GENERATORS:
        run(
            [sys.executable, os.path.join(GEN, g)] + ([] if g == "make_apfonts.py" else ["--write"])
        )


def cmd_build(args):
    sdk = find_sdk()
    if args.release:
        bad = release_refusals(fixture_flags())
        if bad:
            raise SystemExit(
                "refusing a release build - DevData fixtures are set: "
                + "; ".join(bad)
                + " (set each back and rebuild; they are for the simulator and on-watch captures)"
            )
    out = os.path.join(
        ROOT, "release" if args.release else os.path.join(CIQ, "out"), "WoodlandXmas.prg"
    )
    os.makedirs(os.path.dirname(out), exist_ok=True)
    run(
        [
            os.path.join(sdk, "bin", "monkeyc.bat"),
            "-f",
            "monkey.jungle",
            "-o",
            out,
            "-d",
            args.device,
            "-y",
            os.path.join(CIQ, "keys", "developer_key.der"),
        ],
        cwd=CIQ,
    )
    print("built %s for %s%s" % (out, args.device, "  (RELEASE)" if args.release else ""))
    if args.release:
        # the store-style bundle documented in docs/INSTALL.md, from the same source
        iq = os.path.join(os.path.dirname(out), "WoodlandXmas.iq")
        run(
            [
                os.path.join(sdk, "bin", "monkeyc.bat"),
                "-f",
                "monkey.jungle",
                "-o",
                iq,
                "-d",
                args.device,
                "-y",
                os.path.join(CIQ, "keys", "developer_key.der"),
                "-e",
                "-r",
            ],
            cwd=CIQ,
        )
        print("built %s" % iq)


def cmd_sim(args):
    sdk = find_sdk()
    prg = os.path.join(CIQ, "out", "WoodlandXmas.prg")
    cmd_build(argparse.Namespace(device=DEVICE_SIM, release=False))
    # monkeydo stays attached while the app runs, so it is left in the background and the capture is
    # taken after a settle. A second push needs the first one stopped; the pid is printed to do that.
    # monkeydo hands off to simulator.exe, which INHERITS the stdout pipe; a plain Popen then keeps the
    # handle open in the child and the parent's read-to-EOF never returns - the run sits silent for
    # minutes with no monkeydo process left in tasklist (Claude's diagnosis, 2026-12-11). Detach it.
    p = subprocess.Popen(
        [os.path.join(sdk, "bin", "monkeydo.bat"), prg, DEVICE_SIM],
        cwd=CIQ,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        creationflags=getattr(subprocess, "DETACHED_PROCESS", 0),
    )
    print("monkeydo pid %d - the app runs until it is killed" % p.pid)
    import time

    time.sleep(args.settle)
    run(
        [
            sys.executable,
            os.path.join(CIQ, "face_shot.py"),
            "--out",
            args.out,
            "--colour",
            args.colour,
        ]
    )


def cmd_verify(args):
    import numpy as np
    from PIL import Image

    ref = np.asarray(Image.open(TEMPLATE).convert("RGB")).astype(float)
    new = np.asarray(Image.open(args.capture).convert("RGB")).astype(float)
    if ref.shape != new.shape:
        raise SystemExit(
            "capture is %s, template is %s - re-capture at 1x" % (new.shape, ref.shape)
        )
    CREAM = np.array([238, 230, 213])

    def plate_mean(a):
        m = (
            (a[:, :, 0] > 215)
            & (a[:, :, 0] < 245)
            & (a[:, :, 0] - a[:, :, 2] > 18)
            & (a[:, :, 0] - a[:, :, 2] < 45)
        )
        return a[m].mean(0), int(m.sum())

    def ink_box(a, x0, y0, x1, y1):
        d = np.abs(a[y0:y1, x0:x1] - CREAM).sum(2) > 70
        ys, xs = np.nonzero(d)
        return (xs.min() + x0, xs.max() + x0, ys.min() + y0, ys.max() + y0) if len(xs) else None

    def teal_box(a, x0, y0, x1, y1):
        r, g, b = a[:, :, 0], a[:, :, 1], a[:, :, 2]
        m = (b > r + 20) & (g > r + 10) & (a.mean(2) < 190)
        ys, xs = np.nonzero(m[y0:y1, x0:x1])
        return (xs.min() + x0, xs.max() + x0, ys.min() + y0, ys.max() + y0) if len(xs) else None

    print("%-22s %-26s %s" % ("measurement", "template", "build"))
    for label, fn in (
        ("plate mean", lambda a: tuple(int(v) for v in plate_mean(a)[0])),
        ("clock ink", lambda a: teal_box(a, 5, 5, 315, 95)),
        ("date ink", lambda a: teal_box(a, 90, 100, 240, 152)),
        ("140 ink", lambda a: teal_box(a, 60, 165, 126, 198)),
        ("45678 ink", lambda a: teal_box(a, 200, 165, 300, 198)),
        ("99.9 ink", lambda a: teal_box(a, 40, 205, 126, 245)),
        ("temperature ink", lambda a: teal_box(a, 205, 205, 262, 245)),
        ("heart ink", lambda a: ink_box(a, 20, 164, 68, 198)),
        ("feet ink", lambda a: ink_box(a, 166, 166, 200, 198)),
        ("star-above-date ink", lambda a: ink_box(a, 272, 76, 314, 122)),
        ("mail group ink", lambda a: ink_box(a, 246, 112, 308, 164)),
        ("weather icon ink", lambda a: ink_box(a, 166, 205, 202, 246)),
        ("sun marks ink", lambda a: ink_box(a, 20, 282, 60, 316)),
    ):
        print("%-22s %-26s %s" % (label, fn(ref), fn(new)))

    # the arc: crown row and apex, tube x extent; the star centroid
    ys, xs = np.mgrid[0:360, 0:320]
    for name, a in (("template", ref), ("build", new)):
        chrome = (a.max(2) - a.min(2) < 22) & (a.max(2) > 100) & (a.max(2) < 252)
        tube = (
            chrome
            & (np.hypot(xs - 158.0, ys - 347.0) > 25)
            & (np.hypot(xs - 158.0, ys - 347.0) < 37)
            & (ys > 305)
            & (ys < 346)
        )
        ty, tx = np.nonzero(tube)
        top = ty.min()
        apex = tx[ty == top]
        star = chrome & (np.hypot(xs - 158.0, ys - 347.0) < 25)
        sy, sx = np.nonzero(star)
        print(
            "%-22s crown row %d apex mid %.1f  tube x %d..%d  star centroid (%.1f, %.1f)"
            % (name, top, (apex.min() + apex.max()) / 2.0, tx.min(), tx.max(), sx.mean(), sy.mean())
        )

    # the pipe: capsule interiors
    caps = ((32, 62), (88, 118), (144, 174), (200, 230), (256, 286))
    for name, a in (("template", ref), ("build", new)):
        vals = [tuple(int(v) for v in a[256:272, c0:c1].reshape(-1, 3).mean(0)) for c0, c1 in caps]
        print("%-22s capsule interiors %s" % (name, vals))

    rd, nd = ref[:, 5:315].mean(1), new[:, 5:315].mean(1)
    d = rd - nd
    print(
        "row-mean delta (template - build): %.2f   rows the build is lighter by >4: %d   darker: %d"
        % (d.mean(), int((d < -4).sum()), int((d > 4).sum()))
    )


def cmd_review(args):
    run(
        [
            sys.executable,
            os.path.join(GEN, "review.py"),
            "--model",
            args.model,
            "--ref",
            TEMPLATE,
            "--mine",
            args.capture,
            "--out",
            args.out,
        ]
    )


def cmd_push(args):
    """Push the release build to the watch.

    The Venu Sq 2 appears under "This PC" as an MTP device, NOT as a lettered drive, so the PowerShell
    path is the one that actually works on Windows; the drive-letter scan is the fallback for a watch
    that does mount as a volume. The MTP script polls the device afterwards and compares the installed
    size, which is the only verification WPD offers (.Size is always 0 there).
    """
    ps = os.path.join(ROOT, "tools", "push_to_watch.ps1")
    cmd = ["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ps]
    if args.check:
        cmd.append("-Check")
    if args.prg:
        cmd += ["-Prg", args.prg]
    p = subprocess.run(cmd, cwd=ROOT)
    if p.returncode == 0:
        return
    if p.returncode != 2:
        raise SystemExit("MTP push failed with %d" % p.returncode)
    print("no MTP device - trying a lettered drive")
    run(
        [sys.executable, os.path.join(ROOT, "tools", "push_to_watch.py")]
        + (["--check"] if args.check else [])
    )


def main():
    ap = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    sub = ap.add_subparsers(dest="cmd", required=True)

    sub.add_parser("assets", help="regenerate every asset from the template").set_defaults(
        fn=cmd_assets
    )

    b = sub.add_parser("build", help="build the face")
    b.add_argument("--device", default=DEVICE_SIM)
    b.add_argument(
        "--release", action="store_true", help="write into release/ (refuses any DevData fixture)"
    )
    b.set_defaults(fn=cmd_build)

    s = sub.add_parser("sim", help="build, push to the simulator, capture")
    s.add_argument("--out", default=CAPTURE)
    s.add_argument(
        "--colour", default="234,226,207", help="plate colour the capture finds the panel by"
    )
    s.add_argument("--settle", type=float, default=24.0)
    s.set_defaults(fn=cmd_sim)

    v = sub.add_parser("verify", help="measure a capture against the template")
    v.add_argument("--capture", default=CAPTURE)
    v.set_defaults(fn=cmd_verify)

    r = sub.add_parser("review", help="vision-model comparison")
    r.add_argument("--capture", default=CAPTURE)
    r.add_argument("--model", default="google/gemini-3.1-pro-preview")
    r.add_argument(
        "--out", default=os.path.join(ROOT, "docs", "history", "12-atompunk-build", "review.md")
    )
    r.set_defaults(fn=cmd_review)

    p = sub.add_parser("push", help="copy the release build to a connected watch")
    p.add_argument("--check", action="store_true")
    p.add_argument("--prg", default="", help="build to install (default: release/WoodlandXmas.prg)")
    p.set_defaults(fn=cmd_push)

    args = ap.parse_args()
    args.fn(args)


if __name__ == "__main__":
    main()
