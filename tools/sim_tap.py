"""Click or press-and-hold the watch screen inside the CIQ simulator window.

Needed to prove a touch gesture on a face: the simulator takes real mouse input, so a synthetic click at the
panel's centre is the same event the wrist would deliver. The panel is located from the window capture with the
same wood-density mask tools/capture_face.py uses, then converted to screen coordinates.

    python tools/sim_tap.py             # one tap
    python tools/sim_tap.py --hold 1200 # press for 1.2 s (to prove what onHold would receive, if anything)
    python tools/sim_tap.py --times 3   # cycle three plates in one run

Invoke through the `terminal` tool.
"""

import argparse
import ctypes
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "ciq"))
sys.path.insert(0, os.path.join(HERE, "tools"))
import simshot  # noqa: E402
from capture_face import wood_bbox  # noqa: E402

u32 = ctypes.windll.user32
MOUSEEVENTF_LEFTDOWN, MOUSEEVENTF_LEFTUP = 0x0002, 0x0004


def panel_centre():
    wins = simshot.windows(simshot.WINDOW_TITLE)
    if not wins:
        raise SystemExit("simulator window not found")
    h, title, box = wins[0]
    shot = simshot.grab_window(h, box)  # NOT content_bbox: the offset would move the mapping
    if shot is None:
        raise SystemExit("PrintWindow returned nothing")
    rect, n = wood_bbox(np.array(shot.convert("RGB")))
    if rect is None:
        raise SystemExit("no panel found in the window capture (%d wood px)" % n)
    x0, y0, x1, y1 = rect
    return box[0] + (x0 + x1) // 2, box[1] + (y0 + y1) // 2, (x1 - x0 + 1, y1 - y0 + 1)


def press(x, y, hold_s):
    u32.SetCursorPos(int(x), int(y))
    time.sleep(0.15)
    u32.mouse_event(MOUSEEVENTF_LEFTDOWN, 0, 0, 0, 0)
    time.sleep(hold_s)
    u32.mouse_event(MOUSEEVENTF_LEFTUP, 0, 0, 0, 0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--hold", type=float, default=0.08, help="seconds the button stays down")
    ap.add_argument("--times", type=int, default=1)
    ap.add_argument("--gap", type=float, default=1.2, help="seconds between clicks")
    a = ap.parse_args()

    x, y, size = panel_centre()
    print(
        "panel centre (%d,%d), panel %dx%d, hold %.2fs, x%d"
        % (x, y, size[0], size[1], a.hold, a.times)
    )
    for i in range(a.times):
        press(x, y, a.hold)
        print("  click %d sent" % (i + 1))
        time.sleep(a.gap)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
