"""Rewrite DevData.mc for a named profile, so the same face can be captured at the extremes of every metric.

    python gen/devdata_profile.py --profile min
    python gen/devdata_profile.py --profile mid
    python gen/devdata_profile.py --profile max

The values are the ranges the SENSOR can actually deliver, not round numbers: a battery reaches 0, steps reach
five digits, the distance is centimetres on the wire, the weather is tenths of a degree and can be negative,
the date can be the 1st or the 31st, and the clock can be 00:00 or 23:59.
"""

import argparse
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEVDATA = os.path.join(ROOT, "ciq", "source", "DevData.mc")

PROFILES = {
    "min": dict(
        TIME='"00:00"',
        DATE='"Mon 1"',
        HR=40,
        STEPS=0,
        DIST=0,
        ZONE=1,
        BATTERY=0,
        STRESS=0,
        SUNRISE='"05:12"',
        SUNSET='"16:30"',
        WEATHER=-300,
        UNREAD="false",
    ),
    "mid": dict(
        TIME='"12:34"',
        DATE='"Wed 15"',
        HR=120,
        STEPS=12345,
        DIST=1234000,
        ZONE=3,
        BATTERY=55,
        STRESS=50,
        SUNRISE='"06:12"',
        SUNSET='"18:47"',
        WEATHER=150,
        UNREAD="true",
    ),
    "max": dict(
        TIME='"23:59"',
        DATE='"Sat 31"',
        HR=220,
        STEPS=99999,
        DIST=9990000,
        ZONE=5,
        BATTERY=100,
        STRESS=100,
        SUNRISE='"07:59"',
        SUNSET='"21:59"',
        WEATHER=450,
        UNREAD="true",
    ),
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--profile", required=True, choices=sorted(PROFILES))
    a = ap.parse_args()

    vals = PROFILES[a.profile]
    src = open(DEVDATA, encoding="utf-8").read()
    for key, v in vals.items():
        lit = v if isinstance(v, str) else str(v)
        src, n = re.subn(
            r"(const %s\s*=\s*)([^;]+)(;)" % key, lambda m: m.group(1) + lit + m.group(3), src
        )
        if not n:
            print("warning: no const %s in DevData.mc" % key, file=sys.stderr)
    open(DEVDATA, "w", encoding="utf-8", newline="\n").write(src)
    print("DevData.mc -> profile '%s':" % a.profile)
    for k, v in vals.items():
        print("   %-8s %s" % (k, v))
    return 0


if __name__ == "__main__":
    sys.exit(main())
