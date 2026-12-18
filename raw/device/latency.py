#!/usr/bin/python3
# latency.py FILE...: merge `dumpsys SurfaceFlinger --latency` reads (127 frames each, overlapping) into one list
# of present times, then print frames per second and every gap longer than two refreshes.
import sys
period = None; present = set()
for f in sys.argv[1:]:
    for line in open(f):
        p = line.split()
        if len(p) == 1 and p[0].isdigit() and period is None:
            period = int(p[0])
        elif len(p) == 3 and all(x.isdigit() for x in p):
            t = int(p[1])
            if 0 < t < (1 << 62):
                present.add(t)
t = sorted(present)
if len(t) < 2:
    sys.exit("no frames")
period = period or 11111111
span = (t[-1] - t[0]) / 1e9
print(f"refresh {1e9/period:.1f} Hz, {len(t)} frames in {span:.1f} s = {len(t)/span:.1f} fps")
per_s = {}
for x in t:
    per_s[int((x - t[0]) // 1e9)] = per_s.get(int((x - t[0]) // 1e9), 0) + 1
print("per second:", " ".join(str(per_s.get(i, 0)) for i in range(int(span) + 1)))
gaps = [(b - a, (a - t[0]) / 1e9) for a, b in zip(t, t[1:]) if b - a > 2.5 * period]
print(f"gaps over 2 refreshes: {len(gaps)}")
for g, at in sorted(gaps, reverse=True)[:12]:
    print(f"  {g/1e6:7.1f} ms at {at:6.1f} s")
