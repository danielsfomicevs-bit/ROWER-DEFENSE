#!/usr/bin/env python3
"""Neo-tribal BAD SIGIL logo: letters are thorned strokes melted together with a smooth-min so they web like ink."""
import numpy as np, os
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../game/assets/icons")
W, H = 1500, 980
Y, X = np.mgrid[0:H, 0:W].astype(np.float32)
S = {  # strokes in a 0..1 box, y down: point lists
 "B": [[(.12,-.12),(.2,.5),(.1,1.15)],[(-.12,.02),(.45,-.02),(.82,.2),(.6,.42),(.2,.5)],[(.2,.48),(.75,.55),(.92,.8),(.6,1.),(-.05,1.02)]],
 "A": [[(.62,-.2),(.4,.3),(.05,1.18)],[(.5,-.08),(.68,.5),(1.05,1.12)],[(.0,.7),(.5,.6),(1.02,.66)]],
 "D": [[(.15,-.15),(.2,.5),(.12,1.2)],[(-.15,.0),(.55,.0),(.95,.45),(.65,.92),(-.05,1.02)]],
 "S": [[(1.,-.1),(.6,-.0),(.18,.16),(.3,.42),(.7,.55),(.86,.8),(.5,1.),(-.08,1.12)]],
 "I": [[(.5,-.18),(.42,.5),(.52,1.22)],[(.2,.06),(.5,.02),(.82,-.06)],[(.18,1.04),(.5,.98),(.84,.94)]],
 "G": [[(1.02,-.06),(.55,-.0),(.12,.4),(.3,.9),(.75,.98),(.85,.6)],[(.5,.6),(.85,.56),(1.14,.62)],[(.84,.55),(.86,.9),(.78,1.2)]],
 "L": [[(.2,-.2),(.24,.5),(.2,1.)],[(.02,.98),(.5,.97),(1.2,.84)],[(.0,.1),(.24,.04),(.5,-.05)]]}
def bez(pts, n=14):
    p = np.array(pts, float); p = np.vstack([2*p[0]-p[1], p, 2*p[-1]-p[-2]]); o = []
    for i in range(1, len(p)-2):
        for t in np.linspace(0, 1, n, endpoint=False):
            o.append(.5*(2*p[i]+(p[i+1]-p[i-1])*t+(2*p[i-1]-5*p[i]+4*p[i+1]-p[i+2])*t*t+(3*p[i]-p[i-1]-3*p[i+1]+p[i+2])*t**3))
    return np.array(o+[p[-2]])
def seg(a, b, ra, rb):
    ab = b-a; L = ab@ab+1e-6; t = np.clip(((X-a[0])*ab[0]+(Y-a[1])*ab[1])/L, 0, 1)
    return np.hypot(X-a[0]-t*ab[0], Y-a[1]-t*ab[1])-(ra+(rb-ra)*t)
def smin(a, b, k): h = np.clip(.5+.5*(b-a)/k, 0, 1); return b*(1-h)+a*h-k*h*(1-h)
def word(w, x0, y0, cw, ch, gap, th, rng):
    d = np.full((H, W), 1e4, np.float32); x = x0
    for c in w:
        ww = cw*(.62 if c == "I" else 1)
        for st in S[c]:
            p = bez(st)*[ww, ch]+[x, y0]; n = len(p); s = np.full((H, W), 1e4, np.float32)
            r = th*np.sin(np.linspace(.0, np.pi, n))**.55+.8
            for i in range(0, n-1): s = np.minimum(s, seg(p[i], p[i+1], r[i], r[i+1]))
            d = smin(d, s, 26)
            for i in range(5, n-5, 7):  # thorns
                tn = p[i+1]-p[i]; nn = np.array([-tn[1], tn[0]])/np.hypot(*tn)*rng.choice([-1, 1]); q = p[i]+nn*(th+rng.uniform(18, 46))+tn/np.hypot(*tn)*rng.uniform(10, 34)
                d = smin(d, seg(p[i], q, th*.55, .3), 15)
        x += ww+gap
    return d
def star(cx, cy, R, r0):
    d = np.full((H, W), 1e4, np.float32)
    for a, l in ((0, 1), (np.pi/2, .72), (np.pi, 1.1), (3*np.pi/2, .72)): d = smin(d, seg(np.array([cx, cy]), np.array([cx+np.sin(a)*R*l, cy-np.cos(a)*R*l]), r0, .3), 40)
    return d
def lay(img, d, col, off=0.):
    a = np.clip(.5-(d+off), 0, 1)[..., None]; img[..., :3] = img[..., :3]*(1-a)+np.array(col)*a; img[..., 3:] = img[..., 3:]*(1-a)+a
rng = np.random.RandomState(11)
if __name__ == "__main__":
    img = np.zeros((H, W, 4), np.float32)
    st = star(1190, 225, 215, 44); rg = np.abs(np.hypot(X-1190, Y-225)-120+9*np.sin(np.arctan2(Y-225, X-1190)*13))-11
    a, b = word("BAD", 130, 110, 235, 300, 52, 26, rng), word("SIGIL", 110, 545, 235, 300, 42, 25, rng); w = smin(a, b, 34)
    lay(img, rg, (.02, .0, .05), -13); lay(img, rg, (.42, .16, .95)); lay(img, st, (.02, 0, .05), -14); lay(img, st, (1, .1, .55)); lay(img, st, (.72, .02, .42), 12); lay(img, np.abs(np.hypot(X-1190, Y-225)-30)-9, (1, .55, .8))
    lay(img, w, (.02, .0, .05), -17); lay(img, w, (.16, .62, .1)); lay(img, w, (.36, .92, .16), 6); lay(img, np.maximum(w+13, (Y % 9)-3.2), (.62, 1., .42))
    Image.fromarray((np.clip(img, 0, 1)*255).astype(np.uint8)).save(f"{OUT}/logo.png", optimize=True)
