#!/usr/bin/env python3
"""Sculpts every 3D model in the game from signed distance fields.
Output: game/assets/models/<name>.bsm  (tiny binary mesh: pos, normal, rgba8, index)
Vertex alpha: 0..0.5 = limb swing weight, 1.0 = glows in the dark.
Usage: sculpt.py [name ...]"""
import sys, os, struct, numpy as np
from multiprocessing import Pool
from skimage.measure import marching_cubes
import fast_simplification
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../game/assets/models")
V = lambda *a: np.array(a, np.float32)
def hx(s): return tuple(int(s[i:i+2], 16)/255 for i in (0, 2, 4))
INK, BONE, LIME, CYAN, PINK, VIO, ORG, RED, YEL, BLUE, FLESH, TEAL, STEEL, GUM = map(hx, (
 "1a0d24","f4e2bd","6bea2f","37dcdc","ff2a94","7a35e6","ff8c12","ea2a1e","fbe63a","4b9bff","f08a8f","0f8f8f","a9b4c9","a3163f"))
def mixc(a, b, t): return tuple(a[i]*(1-t)+b[i]*t for i in range(3))
# ---- primitives: P (n,3) -> distance
def ell(c, r):
    c, r = V(*c), V(*(r if hasattr(r, '__len__') else (r,)*3))
    def f(P):
        q = P-c; k0 = np.linalg.norm(q/r, axis=1); k1 = np.linalg.norm(q/(r*r), axis=1)
        return np.where(k1 < 1e-6, -r.min(), k0*(k0-1)/np.maximum(k1, 1e-6))
    return f
def cone(a, b, ra, rb):
    a, b = V(*a), V(*b); ab = b-a; L = ab@ab
    def f(P):
        t = np.clip(((P-a)@ab)/L, 0, 1)
        return np.linalg.norm(P-a-t[:, None]*ab, axis=1)-(ra+(rb-ra)*t)
    return f
def tube(pts, rs):
    segs = [cone(pts[i], pts[i+1], rs[i], rs[i+1]) for i in range(len(pts)-1)]
    return lambda P: np.min([s(P) for s in segs], axis=0)
def curl(p0, d, L, r0, r1, bend=(0, 0, 0), n=7):
    """tentacle: starts at p0 heading d, turning by bend per step"""
    p, d, b = V(*p0), V(*d), V(*bend); d = d/np.linalg.norm(d); pts, rs = [p], [r0]
    for i in range(n):
        d = d+b/n; d = d/np.linalg.norm(d); p = p+d*L/n; pts.append(p); rs.append(r0+(r1-r0)*(i+1)/n)
    return tube(pts, rs)
def box(c, h, r=.03):
    c, h = V(*c), V(*h)-r
    def f(P):
        q = np.abs(P-c)-h
        return np.linalg.norm(np.maximum(q, 0), axis=1)+np.minimum(q.max(1), 0)-r
    return f
def cyl(c, r, h, e=.03):
    c = V(*c)
    def f(P):
        q = P-c; d = np.stack([np.hypot(q[:, 0], q[:, 2])-r+e, np.abs(q[:, 1])-h+e], 1)
        return np.linalg.norm(np.maximum(d, 0), axis=1)+np.minimum(d.max(1), 0)-e
    return f
def torus(c, R, r, ax=1):
    c = V(*c); o = [i for i in range(3) if i != ax]
    def f(P):
        q = P-c; return np.hypot(np.hypot(q[:, o[0]], q[:, o[1]])-R, q[:, ax])-r
    return f
def mir(f): return lambda P: f(P*V(1, 1, 1)*np.stack([np.sign(P[:, 0])+(P[:, 0] == 0), np.ones(len(P)), np.ones(len(P))], 1))
def ring(f, n, off=0.):
    """repeat f around Y axis n times"""
    def g(P):
        a = np.arctan2(P[:, 0], P[:, 2])-off; s = 2*np.pi/n; a2 = a-s*np.round(a/s); r = np.hypot(P[:, 0], P[:, 2])
        return f(np.stack([r*np.sin(a2), P[:, 1], r*np.cos(a2)], 1).astype(np.float32))
    return g
def shell(f, t): return lambda P: np.abs(f(P))-t
def inter(f, g): return lambda P: np.maximum(f(P), g(P))
def wob(f, a, fr): return lambda P: f(P)+a*np.sin(P[:, 0]*fr)*np.sin(P[:, 1]*fr)*np.sin(P[:, 2]*fr)
def star2(c, R, inner, t):
    c = V(*c)
    def f(P):
        q = P-c; a = np.arctan2(q[:, 0], q[:, 1]); s = 2*np.pi/5; a = np.abs(a-s*np.round(a/s)); r = np.hypot(q[:, 0], q[:, 1])
        x, y = r*np.sin(a), r*np.cos(a); p1, p2 = np.array([0, R]), np.array([inner*np.sin(s/2), inner*np.cos(s/2)])
        e = p2-p1; n = np.array([-e[1], e[0]]); n = n/np.linalg.norm(n); n = n if n@p1 > 0 else -n
        d2 = (x-p1[0])*n[0]+(y-p1[1])*n[1]
        return np.maximum(d2, np.abs(q[:, 2])-t)*.85
    return f
SCL = (1, .96, .86)
def eyecap(c, r, iris, d):
    """crisp concentric eye: hard-edged colour rings with a spiral iris, laid over the sculpted eyeball"""
    c, dv = V(*c), V(*d); dv = dv/np.linalg.norm(dv); u = np.cross(dv, V(0, 1, .01)); u /= np.linalg.norm(u); w = np.cross(u, dv)
    big = r > .18; S = 26 if big else 14; P, N, C, F = [], [], [], []
    dk = mixc(iris, INK, .72); bands = [(0, .27, INK)]+[(.27+.43*i/4, .27+.43*(i+1)/4, i) for i in range(4 if big else 0)]
    if not big: bands += [(.27, .5, iris), (.5, .7, mixc(iris, INK, .35))]
    bands += [(.7, .84, INK), (.84, 1.5, SCL)]
    def pt(a, t): n = dv*np.cos(a)+(u*np.sin(t)+w*np.cos(t))*np.sin(a); return n
    for a0, a1, col in bands:
        for j in range(S):
            t0, t1 = 2*np.pi*j/S, 2*np.pi*(j+1)/S
            cc = (iris if ((j/S*2-col/4) % 1) < .55 else dk) if isinstance(col, int) else col
            i0 = len(P)
            for a, t in ((a0, t0), (a1, t0), (a1, t1), (a0, t1)): n = pt(a, t); P.append(c+n*r*1.012); N.append(n); C.append((*cc, 1.))
            F += [(i0, i0+1, i0+2)]+([(i0, i0+2, i0+3)] if a0 > 0 else [])
    h = dv+u*-.3+w*.34; h /= np.linalg.norm(h); hu = np.cross(h, w); hu /= np.linalg.norm(hu); hw = np.cross(hu, h); i0 = len(P)
    for j in range(8): t = np.pi*j/4; P.append(c+(h*1.03+(hu*np.sin(t)+hw*np.cos(t))*.15)*r); N.append(h); C.append((1, 1, 1, 1.))
    F += [(i0, i0+j, i0+j+1) for j in range(1, 7)]
    return np.array(P, np.float32), np.array(N, np.float32), np.array(C, np.float32), np.array(F, np.int32)
class M:
    def __init__(s, lo, hi, tris=2200, res=84): s.o, s.e, s.lo, s.hi, s.tris, s.res = [], [], lo, hi, tris, res
    def a(s, f, col, k=.06, limb=0., glow=False): s.o.append((0, f, col, k, 1. if glow else limb*.5)); return s
    def cut(s, f, col, k=.03): s.o.append((1, f, col, k, 0.)); return s
    def eye(s, c, r, iris=LIME, d=(0, 0, 1), k=.01, mirror=False):
        f = ell(c, r); s.a(mir(f) if mirror else f, SCL, k, glow=True); s.e.append((c, r, iris, d))
        if mirror: s.e.append(((-c[0], c[1], c[2]), r, iris, (-d[0], d[1], d[2])))
        return s
    def ev(s, P, color=False):
        d = np.full(len(P), 9., np.float32); C = np.zeros((len(P), 4), np.float32)
        for op, f, col, k, al in s.o:
            di = f(P)
            if op: di = -di; h = np.clip(.5+.5*(di-d)/k, 0, 1); d = d*(1-h)+di*h+k*h*(1-h)
            else: h = np.clip(.5+.5*(d-di)/k, 0, 1); d = d*(1-h)+di*h-k*h*(1-h)
            if color:
                c = np.ones((len(P), 4), np.float32); c[:, :3] = col(P) if callable(col) else col; c[:, 3] = al
                t = np.clip((h-.38)/.24, 0, 1)[:, None]; C = C*(1-t)+c*t
        return (d, C) if color else d
    def build(s, name):
        lo, hi = V(*s.lo), V(*s.hi); step = (hi-lo).max()/s.res; n = np.ceil((hi-lo)/step).astype(int)+1
        ax = [lo[i]+np.arange(n[i])*step for i in range(3)]
        G = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3).astype(np.float32)
        D = np.concatenate([s.ev(G[i:i+150000]) for i in range(0, len(G), 150000)]).reshape(n)
        D[[0, -1]] = np.maximum(D[[0, -1]], step*.3); D[:, [0, -1]] = np.maximum(D[:, [0, -1]], step*.3); D[:, :, [0, -1]] = np.maximum(D[:, :, [0, -1]], step*.3)
        v, f, _, _ = marching_cubes(D, 0., spacing=(step,)*3); v = (v+lo).astype(np.float32)
        if len(f) > s.tris: v, f = fast_simplification.simplify(v, f.astype(np.int32), target_count=s.tris, agg=4)
        v = v.astype(np.float32); e = step*.6
        N = np.stack([s.ev(v+V(*(e if i == j else 0 for j in range(3))))-s.ev(v-V(*(e if i == j else 0 for j in range(3)))) for i in range(3)], 1)
        N /= np.maximum(np.linalg.norm(N, axis=1), 1e-6)[:, None]
        _, C = s.ev(v, True)
        ao = np.clip(s.ev(v+N*.16)/.16, 0, 1)*.55+np.clip(s.ev(v+N*.05)/.05, 0, 1)*.45
        g = C[:, 3] > .75; C[~g, :3] *= (.42+.58*ao[~g])[:, None]
        # Godot front faces are clockwise
        for e in s.e:
            p2, n2, c2, f2 = eyecap(*e); f = np.concatenate([f, f2+len(v)]); v = np.concatenate([v, p2]); N = np.concatenate([N, n2]); C = np.concatenate([C, c2])
        fn = np.cross(v[f[:, 1]]-v[f[:, 0]], v[f[:, 2]]-v[f[:, 0]]); flip = (fn*N[f].mean(1)).sum(1) > 0
        f = f.copy(); f[flip] = f[flip][:, ::-1]
        with open(f"{OUT}/{name}.bsm", "wb") as fh:
            fh.write(struct.pack("<II", len(v), len(f)*3)); fh.write(v.astype("<f4").tobytes()); fh.write(N.astype("<f4").tobytes())
            fh.write((np.clip(C, 0, 1)*255).astype(np.uint8).tobytes()); fh.write(f.astype("<i4").tobytes())
        return f"{name}: {len(v)}v {len(f)}t"
def teeth(m, cy, cz, w, n, L, r, up, col=BONE, depth=0.):
    for i in range(n):
        x = w*(2*i/(n-1)-1) if n > 1 else 0; z = cz-depth*(x/w)**2 if w else cz
        m.a(cone((x, cy, z), (x, cy+(L if up else -L), z+.02), r, r*.15), col, .012)
    return m
R = {}
def reg(f): R[f.__name__] = f; return f
def plin(m, col):  # little ink-black root base every idol grows from
    m.a(ring(curl((0, .05, .16), (0, .1, 1), .36, .1, .02, (0, -.5, 0), 4), 5), mixc(col, INK, .7), .09)
    return m
# ================= IDOLS =================
@reg
def gazer():
    m = plin(M((-.6, 0, -.6), (.6, 1.75, .7), 2600), LIME)
    m.a(tube([(0, .05, 0), (.1, .35, -.04), (-.06, .65, .03), (0, .95, 0)], [.2, .13, .11, .16]), LIME, .1)
    m.a(torus((.04, .4, -.02), .13, .045), VIO, .03).a(torus((-.03, .62, .01), .12, .04), VIO, .03)
    m.a(ell((0, 1.18, -.04), (.42, .36, .36)), LIME, .08)
    for x, y, l in ((-.3, .28, .3), (-.12, .36, .36), (.12, .36, .36), (.3, .28, .3)): m.a(curl((x, 1.12+y*.8, -.06), (x*1.5, 1, -.3), l, .07, .008, (x*1.6, -.3, 0), 4), mixc(LIME, INK, .45), .05)
    return m.cut(ell((0, 1.18, .3), (.36, .2, .22)), INK, .03).eye((0, 1.18, .08), .285, PINK)
@reg
def gnasher():
    m = plin(M((-.7, 0, -.65), (.7, 1.3, .75), 2800), RED)
    m.a(ell((0, .5, -.02), (.52, .5, .46)), RED, .08).a(ell((0, .24, .16), (.46, .2, .4)), RED, .08)
    m.a(mir(curl((.3, .85, -.05), (.8, 1, 0), .5, .13, .01, (-1.2, .6, .3), 6)), BONE, .04)
    m.cut(ell((0, .5, .38), (.44, .22, .4)), GUM, .04)
    teeth(m, .68, .4, .34, 6, .2, .062, False, depth=.16); teeth(m, .3, .44, .32, 5, .2, .066, True, depth=.16)
    m.a(curl((0, .36, .1), (0, .2, 1), .42, .13, .07, (.4, -1., 0), 5), PINK, .03)
    m.eye((.2, .9, .22), .13, YEL, (.2, .3, 1), mirror=True)
    return m.a(ring(curl((0, .62, .4), (0, .7, 1), .2, .06, .005, (0, .4, 0), 3), 6, np.pi/6), INK, .03).cut(ell((0, .62, .62), (.3, .1, .2)), GUM, .02)
@reg
def thorn():
    m = plin(M((-.7, 0, -.7), (.7, 1.75, .7), 2800), PINK)
    m.a(ell((0, .5, 0), (.36, .48, .34)), PINK, .1).a(ell((0, 1.02, 0), (.27, .28, .26)), PINK, .08)
    m.a(ring(cone((0, .35, .26), (0, .5, .64), .075, .005), 6), INK, .04).a(ring(cone((0, .66, .24), (0, .9, .6), .07, .005), 6, np.pi/6), INK, .04)
    m.a(ring(curl((0, 1.18, .14), (0, 1, .5), .5, .075, .004, (0, .6, -.6), 5), 7), mixc(PINK, INK, .55), .04)
    m.a(cone((0, 1.2, 0), (0, 1.7, 0), .1, .005), INK, .04)
    m.cut(mir(ell((.11, 1.04, .24), (.075, .09, .1))), INK, .02).cut(ell((0, .86, .24), (.12, .035, .1)), INK, .02)
    return m.a(mir(ell((.11, 1.03, .19), .045)), YEL, .01, glow=True)
@reg
def bell():
    m = plin(M((-.65, 0, -.65), (.65, 1.6, .65), 2800), CYAN)
    m.a(tube([(0, .05, 0), (0, .5, 0)], [.13, .08]), TEAL, .08)
    m.a(inter(shell(ell((0, .72, 0), (.5, .7, .5)), .045), box((0, 1.2, 0), (.8, .56, .8))), CYAN, .04)
    m.a(torus((0, .67, 0), .5, .065), YEL, .04).a(torus((0, 1.02, 0), .44, .03), TEAL, .03)
    m.a(ring(curl((0, .66, .46), (0, -1, .2), .5, .06, .012, (.6, .3, .5), 5), 7), mixc(CYAN, VIO, .55), .03, limb=.35)
    m.a(torus((0, 1.47, 0), .1, .035, 2), YEL, .03)
    return m.cut(ell((0, 1.02, .5), (.2, .13, .2)), INK, .03).eye((0, 1.02, .34), .15, ORG)
@reg
def hollow():
    m = M((-.7, 0, -.65), (.7, 1.75, .7), 2800)
    m.a(wob(ell((0, .98, 0), (.38, .46, .36)), .0, 1), (.93, .9, 1.), .1).a(cone((0, .85, 0), (0, .12, 0), .36, .46), mixc(VIO, (1, 1, 1), .35), .12)
    m.a(ring(cone((0, .6, .4), (0, .0, .56), .07, .1), 9), VIO, .08).cut(ell((0, -.05, 0), (.4, .3, .4)), INK, .05)
    m.a(mir(curl((.32, .8, .08), (1, .2, .5), .42, .1, .05, (-.4, .8, .9), 5)), (.93, .9, 1.), .06)
    m.cut(ell((0, 1.02, .34), (.26, .25, .12)), INK, .02)
    m.a(mir(torus((.11, 1.04, .26), .06, .02, 2)), PINK, .01, glow=True).a(mir(ell((.11, 1.04, .26), .025)), PINK, .005, glow=True)
    m.a(torus((0, 1.5, -.02), .24, .03), YEL, .01, glow=True)
    return m.a(ell((0, .72, .5), .1), VIO, .01, glow=True)
@reg
def midas():
    m = M((-.65, 0, -.6), (.65, 1.55, .65), 2600)
    m.a(box((0, .72, 0), (.4, .34, .34), .16), YEL, .1).a(mir(cone((.22, .5, .14), (.28, .06, .2), .17, .1)), YEL, .08).a(mir(cone((.2, .5, -.16), (.28, .06, -.2), .16, .1)), YEL, .08)
    m.cut(cone((-.4, 1.1, 0), (.4, 1.1, 0), .09, .09), ORG, .08).cut(cone((0, 1.1, -.4), (0, 1.1, .4), .08, .08), ORG, .08)
    m.cut(ell((0, .62, .36), (.28, .11, .16)), GUM, .03)
    for i in range(5): m.a(box((-.2+.1*i, .62, .3), (.043, .085, .05), .02), (1, 1, 1), .008)
    m.eye((.16, .86, .3), .095, ORG, (0, .1, 1), mirror=True)
    m.a(ring(curl((0, 1.03, .24), (0, 1, .3), .36, .07, .008, (0, .3, .4), 4), 5), ORG, .04)
    return m.a(ell((0, 1.36, 0), .1), PINK, .01, glow=True).a(cone((0, 1., 0), (0, 1.3, 0), .05, .04), ORG, .03)
@reg
def argus():
    m = plin(M((-.7, 0, -.7), (.7, 1.8, .7), 3400, 90), LIME)
    m.a(tube([(0, .05, 0), (.06, .5, 0), (0, .9, 0)], [.24, .22, .3]), TEAL, .1).a(ell((0, 1.1, 0), (.36, .4, .36)), TEAL, .1)
    r = np.random.RandomState(4)
    for i in range(13):
        a = i*2.4; y = .3+i*.1; rr = .24+.13*np.exp(-((y-1.1)/.35)**2); s = .085+.05*r.rand(); c = (rr*np.sin(a), y, rr*np.cos(a))
        m.a(ell(c, s*1.25), mixc(LIME, TEAL, .4), .05); m.eye((c[0]*1.13, c[1], c[2]*1.13), s, (PINK, YEL, ORG)[i % 3], (c[0], .15, c[2]))
    return m.a(ring(curl((0, 1.38, .1), (0, 1, .6), .34, .06, .006, (0, -.8, 0), 4), 6), LIME, .04)
@reg
def brood():
    m = plin(M((-.7, 0, -.7), (.7, 1.45, .7), 2800), ORG)
    m.a(cone((0, .15, 0), (0, .85, 0), .46, .3), ORG, .1).a(torus((0, .98, 0), .3, .11), RED, .07).cut(cone((0, 1.3, 0), (0, .7, 0), .26, .18), INK, .05)
    m.a(ring(cone((0, 1., .22), (0, 1.12, .06), .05, .01), 9), BONE, .015)
    for a, y, s in ((.4, .45, .15), (-.6, .35, .17), (1.7, .5, .14), (-2., .42, .16), (3.1, .55, .14), (-.05, .72, .1)): m.a(ell((.42*np.sin(a), y, .42*np.cos(a)), s), YEL, .05, glow=a in (.4, -2.))
    return m.a(ring(curl((0, .2, .4), (0, 1, .4), .55, .05, .015, (.5, 0, -.5), 5), 4, .6), GUM, .04)
@reg
def rot():
    m = plin(M((-.75, 0, -.75), (.75, 1.6, .75), 2800), LIME)
    m.a(tube([(0, .05, 0), (-.08, .4, 0), (0, .8, 0)], [.14, .1, .13]), TEAL, .08)
    m.a(ring(curl((0, .85, .12), (0, .5, 1), .62, .15, .02, (0, .9, -.2), 6), 6), PINK, .05).a(ring(curl((0, .78, .1), (0, .1, 1), .62, .12, .02, (0, -.4, 0), 5), 6, np.pi/6), mixc(PINK, VIO, .6), .05)
    m.a(ell((0, 1.1, .02), (.23, .25, .23)), BONE, .03).a(box((0, .92, .1), (.12, .08, .1), .04), BONE, .05)
    m.cut(mir(ell((.09, 1.1, .23), (.065, .075, .1))), INK, .02).cut(ell((0, 1., .25), (.03, .04, .06)), INK, .01)
    return m.a(mir(ell((.09, 1.1, .17), .035)), LIME, .01, glow=True)
@reg
def nail():
    m = M((-.45, 0, -.45), (.45, 1.6, .45), 1500, 72)
    m.a(cone((0, .02, 0), (0, 1.15, 0), .2, .1), STEEL, .05).a(cyl((0, 1.22, 0), .3, .07), STEEL, .06).a(ring(cone((0, .1, .1), (0, .02, .38), .09, .02), 5), INK, .06)
    m.a(torus((0, .5, 0), .17, .035), RED, .02).a(torus((.01, .6, 0), .16, .03), RED, .02)
    m.a(ell((0, .92, .04), (.17, .18, .16)), BONE, .04).cut(mir(ell((.065, .94, .18), (.05, .055, .08))), INK, .015)
    return m.a(torus((0, 1.42, 0), .11, .03, 2), YEL, .02, glow=True)
# ================= HORRORS =================
def legs(m, pts, col, limb=1.):
    for a, b, c, r in pts: m.a(mir(tube([a, b, c], [r, r*.8, r*.45])), col, .05, limb=limb)
    return m
@reg
def grub():
    m = M((-.5, 0, -.75), (.5, .85, .65), 1700, 72)
    for i in range(5): m.a(ell((0, .3+.04*np.sin(i*1.6), .25-.22*i), (.28-.035*i, .27-.035*i, .18)), mixc(PINK, FLESH, .3+.12*i), .05)
    m.a(ell((0, .38, .28), (.3, .3, .26)), FLESH, .06).cut(ell((0, .3, .5), (.21, .13, .16)), GUM, .03)
    teeth(m, .4, .5, .14, 4, .1, .045, False, depth=.05); teeth(m, .19, .5, .14, 4, .1, .045, True, depth=.05)
    m.eye((.15, .58, .38), .09, CYAN, (.2, .4, 1), mirror=True)
    return legs(m, [((.2, .2, .2-.24*i), (.34, .16, .22-.24*i), (.38, .02, .24-.24*i), .07) for i in range(4)], mixc(FLESH, INK, .4))
@reg
def skitter():
    m = M((-.7, 0, -.6), (.7, .8, .6), 1500, 72)
    m.a(ell((0, .36, 0), (.24, .22, .26)), ORG, .06).a(curl((0, .42, -.18), (0, .7, -1), .4, .13, .01, (0, 1.6, .8), 5), ORG, .05)
    m.eye((0, .4, .1), .19, LIME, (0, .25, 1))
    return legs(m, [((.15, .34, z*.5), (.42, .58, z), (.6, .02, z*1.5), .06) for z in (.24, 0, -.24)], INK)
@reg
def bloat():
    m = M((-.95, 0, -.7), (.95, 1.65, .8), 2600)
    m.a(ell((0, .85, -.05), (.52, .5, .44)), BLUE, .1).a(ell((0, .62, .12), (.42, .36, .36)), mixc(BLUE, (1, 1, 1), .3), .08)
    m.a(ell((0, 1.28, .14), (.25, .22, .22)), BLUE, .08)
    m.a(mir(tube([(.42, 1.08, 0), (.72, .8, .12), (.68, .36, .28)], [.17, .15, .2])), BLUE, .06, limb=.7).a(mir(ell((.68, .28, .32), (.22, .22, .24))), mixc(BLUE, INK, .35), .04, limb=.7)
    for x in (.56, .68, .8): m.a(mir(cone((x, .3, .5), (x, .3, .66), .055, .008)), BONE, .02, limb=.7)
    m.a(mir(cone((.24, .4, 0), (.26, .08, .06), .2, .17)), mixc(BLUE, INK, .35), .06, limb=.5)
    m.cut(ell((0, 1.18, .34), (.18, .075, .12)), INK, .02); teeth(m, 1.24, .34, .12, 4, .1, .035, False, YEL)
    m.a(mir(ell((.1, 1.36, .32), (.075, .05, .04))), RED, .01, glow=True)
    m.a(mir(curl((.14, 1.44, .08), (.6, 1, 0), .28, .07, .01, (-.6, .4, .4), 4)), BONE, .03)
    return m.a(mir(cone((.14, .75, .44), (.02, .87, .46), .022, .022)), INK, .01).a(mir(cone((.02, .75, .46), (.14, .87, .44), .022, .022)), INK, .01)
@reg
def moth():
    m = M((-1.1, .1, -.6), (1.1, 1.5, .5), 2400, 92)
    m.a(ell((0, .8, 0), (.27, .27, .25)), mixc(VIO, INK, .3), .05).eye((0, .8, .08), .22, RED)
    def wing(p, d, L, w, b):
        return mir(lambda P, f=curl(p, d, L, w, .015, b, 6): f(P*V(1, 1, 1)+V(0, 0, 0)))
    m.a(wing((.18, .9, -.05), (1, .7, -.1), .95, .17, (0, -.9, -.4)), BONE, .05, limb=.8).a(wing((.2, .78, -.05), (1, .1, -.1), .85, .15, (0, -.7, -.4)), PINK, .05, limb=.8).a(wing((.16, .66, -.05), (1, -.6, -.1), .6, .12, (0, -.4, -.4)), VIO, .05, limb=.6)
    m.a(torus((0, 1.24, 0), .2, .028), YEL, .01, glow=True)
    return m.a(ring(curl((0, .6, .08), (0, -1, .2), .4, .05, .008, (0, 0, -.5), 4), 4), INK, .03)
@reg
def mother():
    m = M((-.85, 0, -.85), (.85, 1.5, .8), 2600)
    m.a(wob(ell((0, .8, -.12), (.52, .54, .56)), .02, 14), GUM, .06)
    r = np.random.RandomState(2)
    for i in range(9):
        a, y = i*2.4, .5+.08*i; rr = np.sqrt(max(0, 1-((y-.8)/.54)**2)); c = (.5*rr*np.sin(a), y, -.12+.54*rr*np.cos(a)); m.a(ell(c, .11), ORG, .03, glow=i % 3 == 0)
    m.a(ell((0, .72, .46), (.22, .24, .2)), BONE, .05).cut(mir(ell((.09, .76, .64), (.06, .08, .08))), INK, .015).cut(ell((0, .58, .62), (.1, .04, .08)), INK, .015)
    return legs(m, [((.3, .5, z*.7), (.62, .78, z), (.74, .02, z*1.35), .085) for z in (.34, 0, -.42)], INK)
@reg
def cantor():
    m = M((-.7, 0, -.5), (.7, 1.85, .5), 2300)
    m.a(cone((0, .1, 0), (0, .95, 0), .36, .16), RED, .08).a(ring(cone((0, .3, .26), (0, .0, .38), .07, .08), 7), mixc(RED, INK, .4), .05)
    m.a(star2((0, 1.28, 0), .56, .27, .1), YEL, .04).a(ell((0, 1.26, .08), (.2, .2, .1)), RED, .02)
    m.cut(ell((0, 1.18, .2), (.14, .055, .08)), INK, .01).a(box((0, 1.18, .13), (.12, .03, .03), .01), (1, 1, 1), .005).a(mir(ell((.075, 1.31, .17), (.022, .05, .02))), INK, .005)
    return m.a(mir(curl((.16, .8, .04), (1, .4, .4), .5, .08, .04, (-.2, 1.4, .2), 5)), RED, .05, limb=.5).a(mir(ell((.45, 1.14, .16), .07)), CYAN, .01, glow=True)
@reg
def shears():
    m = M((-.95, 0, -.75), (.95, 1.5, .95), 2500)
    m.a(tube([(0, .4, -.5), (0, .5, -.1), (0, .95, .12)], [.13, .17, .11]), STEEL, .08).a(ell((0, 1.12, .2), (.19, .14, .17)), CYAN, .05)
    m.a(mir(ell((.13, 1.17, .28), (.07, .09, .07))), PINK, .01, glow=True)
    m.a(mir(tube([(.1, .85, .1), (.45, 1.05, .2), (.52, .85, .42)], [.07, .06, .05])), STEEL, .04, limb=.4)
    m.a(mir(curl((.52, .88, .4), (.2, .7, 1), .85, .12, .004, (-.8, -2.2, .2), 7)), (.95, .97, 1), .02, limb=.4)
    m.a(mir(curl((.06, 1.22, .22), (.4, 1, .4), .4, .03, .008, (.5, -.6, 0), 4)), INK, .02)
    return legs(m, [((.1, .48, z), (.4, .7, z-.05), (.52, .02, z-.1), .055) for z in (.05, -.2, -.42)], INK)
@reg
def husk():
    m = M((-.85, 0, -.8), (.85, 1.2, .85), 2500)
    m.a(ell((0, .5, -.08), (.6, .52, .58)), BONE, .06).cut(box((0, -.02, 0), (1, .2, 1)), INK, .04)
    m.a(ell((0, .34, .42), (.3, .2, .24)), BONE, .06)
    m.cut(mir(ell((.24, .58, .42), (.15, .16, .2))), INK, .03).cut(ell((0, .42, .62), (.06, .09, .1)), INK, .02)
    m.a(mir(ell((.24, .56, .36), .055)), RED, .01, glow=True); teeth(m, .24, .58, .2, 5, .1, .045, False, depth=.05)
    m.a(cone((0, .95, .05), (0, 1.15, -.05), .08, .01), INK, .04).a(cone((0, .85, -.35), (0, 1.05, -.5), .08, .01), INK, .04).a(mir(cone((.34, .85, -.1), (.46, 1.05, -.18), .08, .01)), INK, .04)
    return legs(m, [((.4, .28, z), (.66, .26, z*1.1), (.74, .02, z*1.2), .1) for z in (.3, -.05, -.4)], VIO)
# ================= BOSSES =================
@reg
def molar():
    m = M((-1.3, 0, -.9), (1.3, 2.5, 1.), 4200, 100)
    m.a(box((0, 1.15, 0), (.68, .55, .52), .26), BONE, .12).a(mir(cone((.36, .8, .2), (.46, .1, .28), .26, .15)), BONE, .1, limb=.6).a(mir(cone((.34, .8, -.22), (.46, .1, -.28), .25, .14)), BONE, .1, limb=.6)
    m.cut(cone((-.7, 1.78, 0), (.7, 1.78, 0), .13, .13), INK, .1).cut(cone((0, 1.78, -.6), (0, 1.78, .6), .12, .12), INK, .1).cut(ell((.45, 1.5, .4), (.15, .17, .2)), INK, .05)
    m.cut(ell((0, .98, .56), (.48, .23, .3)), GUM, .05); teeth(m, 1.18, .5, .36, 6, .2, .075, False, YEL, .06); teeth(m, .77, .5, .34, 5, .18, .075, True, YEL, .06)
    m.eye((-.28, 1.44, .46), .17, RED, (0, .1, 1)).a(ell((.45, 1.5, .4), .06), RED, .01, glow=True)
    m.a(mir(tube([(.6, 1.25, 0), (1., 1., .15), (1., .6, .4)], [.17, .13, .16])), GUM, .07, limb=.8)
    for x in (.9, 1., 1.1): m.a(mir(cone((x, .55, .5), (x, .42, .72), .06, .01)), BONE, .03, limb=.8)
    return m.a(ring(curl((0, 1.7, .42), (0, 1, .5), .6, .11, .01, (0, .5, .2), 5), 7), YEL, .05).a(torus((0, 1.72, 0), .42, .08), ORG, .05)
@reg
def watcher():
    m = M((-1.35, 0, -1.2), (1.35, 2.7, 1.2), 4200, 100)
    m.a(ell((0, 1.6, -.08), (.78, .74, .7)), VIO, .1).cut(ell((0, 1.6, .56), (.68, .42, .44)), INK, .05).eye((0, 1.6, .12), .6, LIME)
    m.a(ring(curl((0, 1.1, .35), (0, -1, .7), 1.35, .17, .02, (.5, .9, .3), 7), 8), mixc(VIO, PINK, .5), .08, limb=.6)
    for a, y, l in ((-.9, .55, .7), (-.5, .7, .8), (0, .75, .85), (.5, .7, .8), (.9, .55, .7)): m.a(curl((a*.65, 1.6+y*.85, -.08), (a, 1, -.2), l*.7, .12, .01, (a*1.2, -.4, 0), 5), INK, .06)
    for a, y in ((1.9, 1.6), (-1.9, 1.7), (2.6, 2.0), (-2.6, 1.3), (3.1, 1.6)):
        c = (.72*np.sin(a), y, .66*np.cos(a)-.08); m.eye(c, .16, ORG, (c[0], .1, c[2]))
    return m
@reg
def emeth():
    m = M((-1.4, 0, -1.7), (1.4, 3., 1.5), 5200, 110)
    G, D = LIME, mixc(LIME, TEAL, .65)
    m.a(tube([(0, .7, -1.5), (.25, .55, -1.1), (.1, .75, -.6), (0, 1.1, -.1), (0, 1.75, .1), (0, 2.1, .25)], [.05, .14, .32, .5, .32, .3]), G, .12)
    m.a(ell((0, 1.05, .16), (.36, .48, .4)), YEL, .08)
    m.a(ell((0, 2.25, .5), (.36, .27, .52)), G, .1).a(ell((0, 1.92, .5), (.3, .11, .46)), D, .05).cut(ell((0, 2.06, .8), (.4, .09, .55)), GUM, .03)
    teeth(m, 2.14, .92, .26, 6, .16, .05, False, BONE, .3); teeth(m, 1.96, .88, .24, 5, .15, .05, True, BONE, .3)
    m.eye((.27, 2.42, .52), .14, RED, (.7, .3, .8), mirror=True).a(ell((0, 2.52, .62), .09), PINK, .02, glow=True)
    m.a(mir(curl((.2, 2.42, .2), (.7, 1, -.6), .8, .12, .008, (.3, .9, 1.2), 6)), BONE, .04)
    for i, (y, z) in enumerate(((2.35, .02), (2., -.18), (1.65, -.3), (1.3, -.55), (1., -.85), (.75, -1.15))): m.a(cone((0, y-.05, z), (0, y+.22, z-.36), .13-.01*i, .01), PINK, .04)
    m.a(mir(tube([(.4, .85, 0), (.62, .5, .2), (.55, .1, .1), (.58, .06, .45)], [.3, .22, .13, .12])), G, .08, limb=.7)
    m.a(mir(tube([(.35, 1.55, .15), (.75, 1.35, .4), (.7, 1.6, .85)], [.14, .1, .09])), G, .06, limb=.6)
    for dx in (-.14, 0, .14): m.a(mir(cone((.7+dx, 1.62, .86), (.7+dx*1.8, 1.72, 1.14), .05, .006)), INK, .02, limb=.6)
    return m
# ================= WORLD =================
@reg
def dreamer():
    S, H = mixc(TEAL, (1, 1, 1), .35), VIO
    m = M((-1.5, 0, -1.2), (1.5, 2.6, 1.3), 5200, 104)
    m.a(ell((0, 1.15, 0), (.72, .86, .68)), S, .1).a(ell((0, .62, .22), (.42, .32, .42)), S, .12).a(cone((0, .5, -.1), (0, .05, -.1), .42, .62), S, .1)
    m.a(cone((0, 1.12, .62), (0, .92, .78), .07, .11), S, .08)
    m.cut(ell((0, .62, .66), (.2, .1, .16)), GUM, .04).a(torus((0, .62, .6), .16, .045, 2), PINK, .04).cut(ell((0, .62, .66), (.12, .1, .2)), INK, .03)
    m.a(mir(ell((.28, 1.12, .54), (.17, .12, .12))), mixc(S, VIO, .4), .04).a(mir(tube([(.13, 1.08, .65), (.28, 1.03, .67), (.44, 1.09, .58)], [.02, .028, .02])), INK, .01)
    m.cut(ell((0, 1.52, .56), (.3, .17, .2)), INK, .04).eye((0, 1.52, .44), .2, PINK, (0, .25, 1))
    r = np.random.RandomState(7)
    for i in range(15):
        a = np.pi*.32+i*(np.pi*1.36)/14; m.a(curl((.5*np.sin(a), 1.62, .5*np.cos(a)-.08), (np.sin(a), .8, np.cos(a)), 1.1+.4*r.rand(), .13, .015, (r.rand()-.5, -2.4, (r.rand()-.5)), 7), (H, PINK, INK)[i % 3], .05)
    m.a(ring(curl((0, 1.9, .3), (0, 1, .5), .55, .09, .008, (0, .5, -.3), 4), 7), YEL, .04)
    m.a(mir(tube([(1., .04, .55), (1.05, .5, .6), (.98, .8, .66)], [.2, .13, .17])), S, .08)
    for dx, l in ((-.15, .28), (-.05, .36), (.06, .34), (.16, .25)): m.a(mir(tube([(.98+dx, .85, .68), (.98+dx*1.4, .85+l, .7), (.98+dx*1.4, .85+l*1.2, .82)], [.06, .05, .035])), S, .03)
    return m
@reg
def spire():
    m = M((-.9, 0, -.9), (.9, 3.2, .9), 1500, 80)
    for x, z, h, r in ((0, 0, 3.1, .34), (.42, .2, 1.7, .22), (-.38, .25, 2.1, .24), (.1, -.42, 1.4, .2), (-.3, -.35, .9, .2)): m.a(cone((x, 0, z), (x*.7, h, z*.7), r, .012), lambda P: np.array(mixc(RED, INK, .1))*np.clip(1-P[:, 1:2]*.05, 0, 1)+np.array([.0, .28, .0])*np.clip(1-P[:, 1:2], 0, 1), .22)
    return m
@reg
def lattice():
    m = M((-1., 0, -.45), (1., 2.7, .45), 2400, 84)
    m.a(ell((0, 1.7, 0), (.82, .85, .2)), STEEL, .06).a(tube([(0, 0, 0), (.1, .5, 0), (0, 1., 0)], [.3, .14, .2]), STEEL, .12)
    for x, y, r in ((-.36, 2.02, .25), (.3, 2.1, .22), (0, 1.62, .2), (-.42, 1.45, .19), (.45, 1.6, .22), (.1, 1.2, .16), (.0, 2.38, .12), (-.12, 1.98, .08)): m.cut(ell((x, y, 0), (r, r*1.15, .6)), VIO, .1)
    for a in np.linspace(-2.2, 2.2, 8): m.a(cone((.72*np.sin(a), 1.7+.76*np.cos(a), 0), (.98*np.sin(a), 1.7+.98*np.cos(a), 0), .09, .01), STEEL, .06)
    return m
@reg
def column():
    m = M((-.6, 0, -.6), (.6, 1.8, .6), 1400, 64)
    m.a(cyl((0, .1, 0), .52, .1), mixc(LIME, BONE, .6), .02).a(cyl((0, .8, 0), .36, .7), mixc(TEAL, BONE, .35), .04).cut(ring(cone((0, .1, .4), (0, 1.6, .4), .06, .06), 11), INK, .03)
    return m.cut(ell((.2, 1.62, .2), (.4, .3, .4)), VIO, .05).a(torus((0, 1.28, 0), .36, .05), YEL, .03)
@reg
def arch():
    m = M((-1.2, 0, -.4), (1.2, 2.3, .4), 1700, 80)
    m.a(mir(box((.85, .7, 0), (.24, .7, .26), .06)), PINK, .04).a(inter(torus((0, 1.3, 0), .85, .26, 2), box((0, 2.1, 0), (2, .8, 1))), mixc(PINK, VIO, .5), .05)
    m.a(mir(curl((1., 1.4, 0), (1, 1, 0), .6, .11, .01, (-1.2, .8, 0), 5)), INK, .05)
    return m.eye((0, 2.05, .2), .15, YEL).a(ring(cone((0, 0, .1), (0, .02, .2), .05, .02), 5), PINK, .05)
@reg
def spike():
    return M((-.2, -.2, -.5), (.2, .2, .6), 160, 44).a(cone((0, 0, -.3), (0, 0, .55), .13, .005), PINK, .02, glow=True).a(mir(cone((.05, 0, -.2), (.18, 0, -.42), .06, .01)), YEL, .03, glow=True)
@reg
def tooth():
    m = M((-.6, -.7, -.6), (.6, .6, .6), 700, 48)
    return m.a(box((0, .15, 0), (.46, .36, .42), .16), BONE, .08).a(mir(cone((.22, 0, 0), (.28, -.62, 0), .22, .06)), BONE, .08).cut(cone((-.5, .55, 0), (.5, .55, 0), .1, .1), RED, .08)
@reg
def orb(): return M((-.3, -.3, -.3), (.3, .3, .3), 260, 32).a(ell((0, 0, 0), .2), VIO, .01, glow=True).a(torus((0, 0, 0), .24, .03), PINK, .02, glow=True)
# ================= VESSELS: whoever sits at the end of the road =================
def hands(m, x, y, z, col, s=1.):
    m.a(mir(tube([(x*.85, y*.5, z-.3), (x, y*.8, z-.1), (x, y, z)], [.2*s, .15*s, .17*s])), col, .08)
    for dx, l in ((-.14, .2), (-.05, .27), (.05, .26), (.14, .18)): m.a(mir(tube([(x+dx, y+.05, z+.02), (x+dx*1.4, y+l, z+.06), (x+dx*1.3, y+l*1.15, z+.17)], [.06*s, .05*s, .03*s])), col, .03)
    return m
@reg
def v_butcher():
    m = M((-1.6, 0, -1.1), (1.6, 2.8, 1.3), 5200, 104); F = mixc(PINK, FLESH, .75)
    m.a(ell((0, .72, -.05), (1., .78, .7)), F, .1).a(ell((0, .6, .3), (.72, .62, .5)), BONE, .05).a(mir(ell((.95, 1.05, 0), (.36, .34, .34))), F, .12)
    for x, y in ((-.3, .75), (.2, .5), (.34, .9), (-.12, .4)): m.a(ell((x, y, .74), (.13, .1, .06)), RED, .03)
    m.a(ell((0, 1.72, .12), (.62, .56, .54)), F, .1).a(cone((0, 1.58, .5), (0, 1.55, .86), .29, .24), mixc(PINK, FLESH, .3), .07).cut(mir(ell((.1, 1.57, 1.1), (.055, .1, .12))), INK, .02)
    m.a(mir(curl((.4, 2.05, .05), (1, .7, .3), .55, .19, .03, (.3, -1.6, .8), 5)), F, .06)
    m.cut(ell((0, 1.27, .6), (.34, .1, .3)), GUM, .03); teeth(m, 1.32, .66, .24, 5, .12, .05, False, YEL, .1).a(mir(cone((.3, 1.3, .52), (.42, 1.62, .72), .08, .008)), BONE, .02)
    m.eye((.28, 1.9, .5), .13, RED, (.25, .3, 1), mirror=True).a(ring(curl((0, 2.12, .2), (0, 1, .1), .45, .07, .006, (0, .2, -.6), 4), 5), INK, .03)
    m.a(tube([(1.05, 1.05, .1), (1.3, .95, .5), (1.2, 1.25, .8)], [.26, .2, .19]), F, .08).a(tube([(-1.05, 1.05, .1), (-1.25, .6, .4), (-.95, .3, .7)], [.26, .22, .22]), F, .08)
    m.a(cone((1.2, 1.05, .82), (1.2, 1.6, .82), .07, .07), ORG, .02).a(box((1.12, 2.05, .82), (.38, .46, .05), .04), STEEL, .02).a(box((.78, 2.05, .82), (.06, .46, .03), .02), (1, 1, 1), .02)
    return m.cut(ell((1.34, 2.35, .82), (.07, .07, .3)), INK, .01)
@reg
def v_weaver():
    m = M((-1.7, 0, -1.4), (1.7, 2.8, 1.3), 5600, 108); D = mixc(VIO, INK, .35)
    m.a(ell((0, .62, -.45), (.78, .62, .75)), D, .1).a(cone((0, .5, .1), (0, 1.35, .2), .45, .24), VIO, .12)
    for i in range(4): m.a(ell((0, .8+.12*i, -.95+.24*i), (.2, .08, .1)), PINK, .03, glow=i % 2 == 0)
    m.a(ell((0, 1.78, .28), (.4, .5, .36)), BONE, .06).cut(ell((0, 1.5, .62), (.13, .035, .1)), INK, .015)
    m.eye((.15, 1.82, .54), .105, RED, (.15, .1, 1), mirror=True).eye((.27, 2.02, .44), .07, RED, (.4, .4, 1), mirror=True).eye((0, 2.1, .53), .085, LIME, (0, .4, 1))
    m.a(ell((0, 2.12, -.02), (.5, .4, .4)), INK, .05).a(ell((0, 2.52, -.12), (.25, .22, .24)), INK, .06).a(mir(cone((.1, 2.45, 0), (.5, 2.75, .2), .03, .02)), STEEL, .01)
    m.a(mir(curl((.36, 1.95, .1), (.6, -1, .3), .9, .1, .02, (.5, .4, .2), 6)), INK, .04)
    for z, r, h in ((.55, 1.25, 1.35), (.15, 1.55, 1.6), (-.3, 1.55, 1.55), (-.75, 1.25, 1.35)): m.a(mir(tube([(.3, .75, z*.5), (r*.7, h, z*.9), (r, .7, z*1.2), (r*1.02, .02, z*1.4)], [.13, .1, .08, .03])), D, .05)
    return hands(m, .42, 1.05, .8, BONE, .55)
@reg
def v_prophet():
    m = M((-1.6, 0, -1.), (1.6, 3., 1.2), 5200, 104); W = (.96, .93, 1.)
    m.a(cone((0, 0, -.05), (0, 1.15, 0), .95, .4), W, .1).a(ring(cone((0, 0, .9), (0, 1., .36), .1, .06), 13), mixc(W, VIO, .5), .07)
    m.a(ell((0, 1.72, .1), (.56, .68, .3)), YEL, .06).a(ell((0, 1.66, .36), (.09, .22, .16)), YEL, .05)
    for i in range(13):
        a = -1.95+i*3.9/12; l = 1.3 if i % 2 else 1.02; m.a(cone((.45*np.sin(a), 1.75+.55*np.cos(a), .0), (l*np.sin(a), 1.75+l*np.cos(a), -.05), .13, .01), ORG if i % 2 else YEL, .04)
    m.a(tube([(-.6, 1.9, .28), (0, 1.86, .47), (.6, 1.9, .28)], [.12, .14, .12]), RED, .02).a(mir(curl((.52, 1.88, .1), (1, -.6, 0), .6, .1, .03, (0, -1.2, .5), 5)), RED, .03)
    m.cut(ell((0, 1.36, .42), (.2, .07, .16)), INK, .02).eye((0, 2.16, .34), .13, CYAN, (0, .2, 1))
    m.a(mir(curl((.18, 1.84, .5), (0, -1, .15), .55, .035, .02, (0, -.4, -.3), 4)), CYAN, .01, glow=True)
    m.a(mir(tube([(.7, .75, .2), (.62, .7, .7), (.1, .95, .82)], [.2, .17, .12])), W, .08)
    for i in range(4): m.a(mir(tube([(.07, .98, .84-.05*i+.02), (.05, 1.28-.03*i, .86-.07*i)], [.05, .035])), YEL, .02)
    return m
@reg
def v_raver():
    m = M((-1.5, 0, -1.1), (1.5, 2.9, 1.2), 5600, 106); S = mixc(CYAN, (1, 1, 1), .15)
    m.a(ell((0, .5, 0), (.82, .56, .6)), ORG, .1).a(torus((0, .98, 0), .42, .17), ORG, .08).a(ell((0, .5, .5), (.26, .26, .12)), INK, .03).a(star2((0, .5, .6), .22, .1, .05), LIME, .01, glow=True)
    m.a(ell((0, 1.6, .05), (.74, .66, .62)), S, .08).eye((.29, 1.76, .42), .29, PINK, (.2, .15, 1), mirror=True)
    m.cut(ell((0, 1.25, .56), (.46, .16, .34)), INK, .03); teeth(m, 1.35, .58, .36, 8, .11, .055, False, (1, 1, 1), .16); teeth(m, 1.14, .56, .32, 7, .1, .055, True, (1, 1, 1), .15)
    m.a(curl((.08, 1.16, .6), (.1, -.4, 1), .42, .12, .08, (.2, -.9, 0), 5), PINK, .02).a(ell((.13, 1.04, .9), (.05, .03, .05)), YEL, .01, glow=True)
    m.a(mir(cyl((0, 0, 0), .01, .01)), INK, .01)
    for dx in (-1, 1): m.a(cone((dx*.7, 1.55, 0), (dx*.95, 1.55, 0), .32, .3), PINK, .02).a(cone((dx*.93, 1.55, 0), (dx*1.02, 1.55, 0), .17, .15), LIME, .01, glow=True)
    m.a(inter(torus((0, 1.6, 0), .84, .1, 2), box((0, 2.3, 0), (2, .8, 1))), INK, .04)
    for x, l, b in ((-.42, .62, -.8), (-.2, .8, -.4), (0, .9, 0), (.2, .8, .4), (.42, .62, .8)): m.a(curl((x, 2.1, .1), (x*1.4, 1, .1), l, .17, .008, (b, .2, -1.4), 6), LIME, .06).a(curl((x*.8, 2.05, -.25), (x*1.2, 1, -.6), l, .17, .008, (b, 0, -.8), 5), mixc(LIME, TEAL, .4), .06)
    return hands(m, 1.05, .85, .45, S, 1.)
@reg
def v_digger():
    m = M((-1.6, 0, -1.1), (1.6, 2.9, 1.2), 5200, 104); C = mixc(TEAL, INK, .45)
    m.a(cone((0, 0, 0), (0, 1.3, .05), .9, .42), C, .1).a(ring(cone((0, 0, .85), (0, 1., .45), .1, .05), 9), mixc(C, INK, .5), .06).a(ell((0, .12, .4), (1.05, .2, .65)), mixc(ORG, INK, .72), .12)
    m.a(ell((0, 1.72, .2), (.46, .48, .44)), BONE, .05).a(box((0, 1.36, .36), (.26, .14, .2), .07), BONE, .06)
    m.cut(mir(ell((.18, 1.74, .58), (.13, .15, .16))), INK, .02).cut(ell((0, 1.56, .66), (.05, .08, .1)), INK, .01); teeth(m, 1.42, .55, .18, 5, .1, .04, False, (1, 1, 1), .05)
    m.a(mir(ell((.18, 1.73, .46), .06)), LIME, .01, glow=True)
    m.a(cyl((0, 2.06, .08), .92, .06, .03), INK, .03).a(cyl((0, 2.34, .04), .46, .3, .08), INK, .06).a(torus((0, 2.14, .06), .47, .06), RED, .02).a(torus((0, 2.06, .08), .9, .05), VIO, .03)
    m.a(tube([(.6, 1.05, .1), (1.05, .95, .35), (1.05, 1.15, .6)], [.23, .17, .14]), C, .08).a(tube([(-.6, 1.05, .1), (-1.05, .8, .35), (-.95, .9, .65)], [.23, .17, .14]), C, .08)
    m.a(cone((1.1, .15, .62), (1.05, 2.1, .62), .055, .055), ORG, .02).a(ell((1.03, 2.32, .62), (.27, .38, .07)), STEEL, .03)
    m.a(cyl((-.95, .55, .75), .17, .04), INK, .01).a(ell((-.95, .7, .75), (.13, .16, .13)), YEL, .01, glow=True).a(cyl((-.95, .88, .75), .15, .035), INK, .01)
    return m
@reg
def v_acolyte():
    m = M((-1.4, 0, -1.1), (1.4, 3., 1.2), 5200, 104); R_ = mixc(RED, GUM, .45)
    m.a(cone((0, 0, 0), (0, 1.35, 0), .92, .36), R_, .1).a(ring(cone((0, 0, .88), (0, 1.1, .4), .11, .05), 11), mixc(R_, INK, .4), .07).a(torus((0, 1.28, 0), .42, .13), mixc(R_, INK, .5), .08)
    m.a(cone((0, 1.2, 0), (0, 2.2, 0), .4, .34), BONE, .06)
    for a, y, l in ((.2, 2.12, .55), (1.3, 2.15, .8), (2.4, 2.1, .5), (3.6, 2.16, .7), (4.7, 2.1, .6), (5.6, 2.14, .75)): m.a(tube([(.33*np.sin(a), y, .33*np.cos(a)), (.4*np.sin(a), y-l*.6, .4*np.cos(a)), (.42*np.sin(a), y-l, .42*np.cos(a))], [.09, .07, .1]), BONE, .05)
    m.cut(ell((0, 2.24, 0), (.24, .1, .24)), ORG, .04).a(cone((0, 2.15, 0), (0, 2.42, 0), .025, .02), INK, .01).a(tube([(0, 2.42, 0), (.03, 2.56, 0), (-.02, 2.74, 0), (.03, 2.94, 0)], [.1, .15, .09, .01]), ORG, .02, glow=True).a(ell((0, 2.52, .05), (.08, .12, .1)), YEL, .01, glow=True)
    m.cut(mir(ell((.14, 1.86, .38), (.09, .05, .12))), INK, .02).cut(ell((0, 1.6, .4), (.1, .13, .14)), INK, .02).a(mir(ell((.14, 1.85, .29), .035)), ORG, .01, glow=True)
    m.eye((0, .82, .52), .2, YEL, (0, .15, 1)).a(torus((0, .82, .6), .27, .05, 2), YEL, .03)
    m.a(mir(tube([(.55, 1.1, .05), (.95, .75, .4), (.42, .5, .78)], [.22, .24, .15])), R_, .08)
    return hands(m, .36, .5, .82, BONE, .6)
# ================= NEW IDOLS =================
@reg
def undertow():
    m = plin(M((-.8, 0, -.7), (.8, 1.7, .8), 3000), CYAN)
    m.a(ell((0, .5, 0), (.46, .5, .42)), BLUE, .1).a(ell((0, .42, .2), (.34, .34, .3)), CYAN, .08).a(curl((0, .75, -.12), (0, 1, -.4), 1.25, .42, .03, (0, -.6, 4.4), 8), BLUE, .09)
    m.a(curl((0, .95, -.2), (0, 1, -.1), .9, .26, .02, (0, -1.2, 4.6), 7), (1, 1, 1), .04).cut(ell((0, .48, .5), (.28, .13, .2)), INK, .03); teeth(m, .55, .44, .2, 5, .11, .04, False, depth=.05)
    m.eye((.2, .8, .32), .11, ORG, (.2, .2, 1), mirror=True)
    return m.a(mir(curl((.4, .5, .05), (1, .4, .4), .55, .13, .015, (-.4, 1.4, .8), 6)), CYAN, .05).a(ring(ell((0, .1, .5), .09), 7), (1, 1, 1), .04)
@reg
def swallow():
    m = M((-.75, 0, -.7), (.75, 1.9, .75), 3000)
    m.a(cone((0, 0, -.14), (0, .62, -.16), .5, .3), INK, .1).a(ring(curl((0, .1, .42), (0, .2, 1), .3, .1, .02, (0, .9, 0), 4), 7), VIO, .05)
    m.a(torus((0, 1.12, .06), .47, .16, 2), VIO, .06).a(ell((0, 1.12, -.12), (.46, .46, .16)), INK, .05).a(torus((0, 1.12, .07), .31, .04, 2), PINK, .02, glow=True).a(torus((0, 1.12, .08), .19, .03, 2), CYAN, .02, glow=True).a(ell((0, 1.12, .07), .08), (1, 1, 1), .01, glow=True)
    for i in range(10): a = i*2*np.pi/10; m.a(cone((.42*np.sin(a), 1.12+.42*np.cos(a), .16), (.22*np.sin(a), 1.12+.22*np.cos(a), .22), .055, .008), BONE, .02)
    for i, a in enumerate((-1.1, -.55, 0, .55, 1.1)): m.a(curl((.5*np.sin(a), 1.12+.5*np.cos(a), 0), (np.sin(a), np.cos(a), -.2), .42, .09, .006, (np.sin(a+1.2), .1, -.3), 5), INK, .04)
    return m
@reg
def jackpot():
    m = M((-.75, 0, -.55), (.8, 1.85, .7), 3000)
    m.a(box((0, .72, 0), (.44, .62, .32), .1), YEL, .05).a(box((0, .1, .02), (.54, .1, .42), .05), RED, .04).a(ell((0, 1.34, 0), (.44, .3, .32)), RED, .05)
    m.cut(box((0, .92, .36), (.36, .16, .12), .03), INK, .02)
    for i, c in enumerate((PINK, LIME, PINK)): m.a(ell((-.23+.23*i, .92, .25), (.1, .13, .08)), (1, 1, 1), .01, glow=True).a(ell((-.23+.23*i, .92, .32), (.05, .07, .03)), c, .005, glow=True)
    m.cut(ell((0, .48, .36), (.3, .13, .16)), GUM, .02); teeth(m, .57, .34, .23, 6, .09, .04, False); teeth(m, .39, .34, .2, 5, .08, .04, True)
    m.eye((0, 1.36, .22), .17, CYAN, (0, .2, 1)).a(tube([(.42, .8, 0), (.62, .85, 0), (.64, 1.4, .04)], [.06, .05, .04]), STEEL, .02).a(ell((.64, 1.48, .04), .11), PINK, .01, glow=True)
    return m.a(ring(cone((0, 1.56, .14), (0, 1.8, .24), .06, .006), 5), YEL, .03).a(torus((0, 1.56, 0), .17, .04), YEL, .02)
@reg
def sub():
    m = M((-.7, 0, -.6), (.7, 1.8, .7), 2800)
    m.a(box((0, .5, 0), (.52, .46, .38), .07), mixc(INK, VIO, .4), .04).a(box((0, 1.24, 0), (.4, .28, .32), .07), mixc(INK, VIO, .4), .04)
    m.a(torus((0, .5, .37), .33, .06, 2), PINK, .02).cut(ell((0, .5, .46), (.3, .3, .16)), INK, .02).a(ell((0, .5, .32), (.13, .13, .12)), PINK, .01, glow=True).a(torus((0, .5, .34), .21, .025, 2), LIME, .01, glow=True)
    m.eye((-.18, 1.26, .27), .13, LIME).eye((.18, 1.26, .27), .13, LIME).a(mir(curl((.32, 1.45, 0), (.7, 1, 0), .38, .08, .008, (-1.2, .5, .3), 5)), BONE, .03)
    m.a(mir(cone((.36, .1, .2), (.42, 0, .34), .12, .1)), BONE, .04)
    return m.a(mir(curl((.5, .5, -.1), (1, .1, -.1), .5, .05, .025, (-.4, -1.6, .6), 6)), LIME, .02)
# ================= NEW HORRORS =================
@reg
def doll():
    m = M((-.85, .05, -.5), (.85, 1.6, .5), 2300, 88); P = (1., .93, .88)
    m.a(cone((0, .3, 0), (0, .75, 0), .36, .12), PINK, .06).a(ring(cone((0, .3, .32), (0, .42, .22), .09, .05), 8), (1, 1, 1), .03).a(ell((0, 1.05, .02), (.32, .32, .3)), P, .05)
    m.a(ell((0, 1.2, -.06), (.36, .27, .33)), YEL, .04).a(mir(ell((.36, 1.12, -.04), (.13, .2, .13))), YEL, .05).a(mir(ell((.3, 1.36, 0), (.12, .08, .06))), RED, .02)
    m.cut(ell((.12, 1.05, .28), (.09, .1, .1)), INK, .01).eye((-.12, 1.05, .22), .1, BLUE).a(ell((.12, 1.05, .2), .035), RED, .005, glow=True).a(ell((0, .9, .29), (.06, .03, .03)), RED, .005)
    m.a(tube([(.05, 1.3, .24), (.16, 1.18, .3), (.12, .96, .3), (.2, .86, .24)], [.012]*4), INK, .004)
    m.a(mir(tube([(.12, .7, .05), (.36, .62, .2), (.4, .5, .36)], [.06, .05, .06])), P, .03).a(mir(cone((.12, .32, .02), (.14, .1, .06), .07, .08)), P, .03, limb=.4)
    return m.a(mir(curl((.12, .75, -.18), (1, .6, -.3), .75, .12, .012, (0, -.9, -.4), 6)), CYAN, .04, limb=.8).a(mir(curl((.12, .66, -.18), (1, -.1, -.3), .6, .1, .012, (0, -.6, -.4), 6)), VIO, .04, limb=.8)
@reg
def leech():
    m = M((-.55, 0, -1.), (.55, 1.05, .8), 2100, 84); D = mixc(GUM, INK, .35)
    m.a(tube([(0, .16, -.9), (.16, .2, -.6), (-.1, .26, -.25), (.04, .36, .1), (0, .52, .4)], [.05, .15, .23, .28, .3]), D, .08)
    for i, z in enumerate((-.62, -.36, -.1, .14)): m.a(ell((0, .42+.05*i, z), (.12, .1, .07)), CYAN, .03, glow=True)
    m.a(torus((0, .56, .56), .24, .11, 2), PINK, .05).cut(ell((0, .56, .62), (.2, .2, .22)), INK, .03)
    for i in range(9): a = i*2*np.pi/9; m.a(cone((.23*np.sin(a), .56+.23*np.cos(a), .6), (.09*np.sin(a), .56+.09*np.cos(a), .66), .04, .006), BONE, .012)
    m.a(mir(curl((.22, .3, -.1), (1, .2, 0), .3, .09, .01, (0, -.4, .8), 4)), mixc(D, PINK, .5), .05, limb=.8).a(mir(curl((.2, .22, -.45), (1, .1, 0), .26, .08, .01, (0, -.4, .8), 4)), mixc(D, PINK, .5), .05, limb=.8)
    return m.eye((.2, .84, .34), .075, YEL, (.4, .6, .6), mirror=True)
@reg
def skip():
    m = M((-.7, 0, -.55), (.7, 1.65, .6), 2300, 88)
    m.a(box((0, 1.08, 0), (.4, .32, .28), .07), mixc(VIO, INK, .3), .03).cut(box((0, 1.08, .3), (.32, .24, .08), .05), INK, .02).a(box((0, 1.08, .22), (.3, .22, .03), .03), (.75, 1., 1.), .005, glow=True)
    m.a(mir(ell((.12, 1.14, .26), (.045, .08, .02))), INK, .004, glow=True).a(tube([(-.17, .98, .26), (-.06, .93, .265), (.06, .98, .265), (.17, .93, .26)], [.02]*4), INK, .004, glow=True)
    m.a(cone((.04, 1.35, 0), (.32, 1.62, -.05), .022, .015), STEEL, .01).a(cone((-.04, 1.35, 0), (-.28, 1.58, -.05), .022, .015), STEEL, .01).a(mir(ell((.3, 1.6, -.05), .04)), PINK, .01, glow=True)
    m.a(tube([(0, .8, 0), (0, .5, 0)], [.1, .13]), INK, .04)
    m.a(mir(tube([(.08, .5, 0), (.2, .28, .12), (.22, .03, .06)], [.09, .07, .1])), CYAN, .04, limb=1.)
    return m.a(mir(curl((.12, .68, 0), (1, .1, .3), .6, .05, .03, (-.2, -1.4, .6), 6)), LIME, .02, limb=.8)
@reg
def veil():
    m = M((-.75, 0, -.65), (.75, 1.9, .65), 2500, 90); W = (.8, .74, 1.)
    m.a(cone((0, .05, 0), (0, 1.1, 0), .5, .2), W, .08).a(ring(cone((0, .02, .46), (0, 1., .2), .09, .04), 9), VIO, .06, limb=.4).a(ell((0, 1.34, .02), (.26, .33, .26)), W, .06)
    m.a(shell(inter(ell((0, 1.36, -.02), (.42, .48, .42)), box((0, 1.4, -.35), (1, 1, .45))), .03), PINK, .03)
    m.cut(ell((0, 1.32, .26), (.15, .22, .12)), INK, .02).eye((0, 1.36, .14), .1, PINK).a(torus((0, 1.4, -.12), .54, .035, 2), YEL, .01, glow=True)
    return m.a(mir(curl((.18, .98, .06), (1, .3, .5), .55, .1, .03, (-.6, 1.6, .2), 6)), W, .05, limb=.5).a(mir(ell((.5, 1.42, .26), .06)), YEL, .01, glow=True)
# ================= NEW BOSSES =================
@reg
def jack():
    m = M((-1.4, 0, -1.2), (1.4, 3.3, 1.2), 5400, 112)
    m.a(box((0, .62, 0), (.76, .56, .72), .06), BLUE, .03)
    for x in (-1, 1): m.a(box((x*.72, .62, .68), (.09, .6, .09), .04), YEL, .02).a(box((x*.72, .62, -.68), (.09, .6, .09), .04), YEL, .02)
    m.a(star2((0, .66, .74), .4, .18, .06), PINK, .01).eye((0, .64, .72), .15, LIME).cut(box((0, 1.25, 0), (.62, .2, .58), .05), INK, .03).a(box((0, 1.45, -.86), (.74, .5, .06), .03), BLUE, .02).a(box((0, 1.45, -.8), (.5, .3, .04), .03), YEL, .02)
    for i in range(5): m.a(torus((0, 1.2+.15*i, 0), .27-.01*i, .055), STEEL if i % 2 else PINK, .02)
    m.a(ring(cone((0, 1.92, .2), (0, 1.82, .6), .15, .03), 8), RED, .04).a(ell((0, 2.35, .05), (.5, .48, .46)), (1., .94, .9), .05)
    m.eye((.2, 2.48, .4), .14, RED, (.15, .1, 1), mirror=True).a(ell((0, 2.3, .54), .12), RED, .02, glow=True)
    m.cut(ell((0, 2.08, .42), (.36, .13, .26)), INK, .02); teeth(m, 2.16, .46, .28, 7, .12, .045, False, YEL, .12); teeth(m, 1.99, .44, .25, 6, .1, .045, True, YEL, .12)
    for x, c in ((-1, VIO), (1, LIME)): m.a(curl((x*.28, 2.68, 0), (x*.7, 1, 0), .95, .26, .03, (x*1.8, -2.2, .2), 7), c, .05).a(ell((x*1.13, 2.62, .04), .1), YEL, .02, glow=True)
    m.a(curl((0, 2.75, -.05), (0, 1, -.2), .6, .2, .03, (.3, -.2, -2.2), 6), PINK, .05)
    m.a(mir(tube([(.2, 1.86, .05), (.75, 1.75, .3), (.9, 2.05, .6)], [.1, .08, .08])), PINK, .04, limb=.6)
    for dx in (-.12, 0, .12): m.a(mir(cone((.9+dx, 2.1, .62), (.9+dx*1.7, 2.34, .82), .05, .008)), (1, 1, 1), .02, limb=.6)
    return m.a(mir(cone((.5, .1, .5), (.62, 0, .7), .2, .16)), BONE, .05, limb=.8).a(mir(cone((.5, .1, -.5), (.62, 0, -.62), .2, .16)), BONE, .05, limb=.8)
@reg
def angler():
    m = M((-1.35, 0, -1.8), (1.35, 2.9, 1.7), 5600, 116); D = mixc(TEAL, INK, .35)
    m.a(ell((0, 1.05, -.1), (.86, .82, 1.)), D, .12).a(ell((0, .66, .25), (.7, .5, .85)), mixc(TEAL, BONE, .45), .12).a(tube([(0, 1., -.9), (0, 1., -1.3), (0, 1.1, -1.5)], [.4, .2, .1]), D, .1)
    m.a(cone((0, 1.05, -1.4), (0, 1.75, -1.75), .16, .03), PINK, .06, limb=.5).a(cone((0, 1.05, -1.4), (0, .5, -1.75), .16, .03), PINK, .06, limb=.5)
    m.cut(ell((0, .98, .85), (.66, .42, .72)), GUM, .05).cut(ell((0, .98, .5), (.4, .28, .5)), INK, .05)
    for i in range(8): x = -.6+i*1.2/7; z = .98-.55*(x/.6)**2; m.a(cone((x, 1.36, z), (x*.95, .98-.1*(i % 2), z+.08), .062, .008), BONE, .015).a(cone((x, .62, z-.02), (x*.95, 1.02+.12*(i % 2), z+.12), .066, .008), BONE, .015)
    m.eye((.5, 1.52, .42), .21, YEL, (.6, .45, .8), mirror=True)
    m.a(curl((0, 1.75, .1), (0, 1, -.2), 1.7, .11, .03, (0, -1.6, 3.6), 9), D, .06).a(ell((0, 1.98, 1.28), .19), LIME, .02, glow=True).a(ring(cone((0, 0, 0), (0, .01, .01), .001, .001), 2), INK, .001)
    for i, z in enumerate((-.75, -.4, -.05)): m.a(cone((0, 1.7-.05*i, z), (0, 2.35-.1*abs(i-1), z-.3), .12, .01), PINK, .05)
    m.a(mir(curl((.8, .95, -.05), (1, .1, -.3), .75, .22, .02, (0, -.7, -.8), 6)), PINK, .06, limb=.8)
    return m.a(mir(tube([(.5, .45, .3), (.78, .3, .5), (.7, .02, .7)], [.22, .14, .12])), D, .08, limb=.8).a(mir(tube([(.5, .45, -.5), (.8, .3, -.5), (.75, .02, -.35)], [.22, .14, .12])), D, .08, limb=.8)
@reg
def host():
    m = M((-1.6, 0, -1.2), (1.6, 3.2, 1.3), 5800, 118); S = mixc(RED, INK, .15)
    m.a(cone((0, .75, 0), (0, 1.6, 0), .3, .5), S, .08).a(cone((0, 1., .3), (0, 1.62, .42), .06, .2), (1, 1, 1), .03).a(mir(ell((.12, 1.5, .5), (.13, .08, .06))), LIME, .02).a(ell((0, 1.5, .53), .05), YEL, .01)
    m.a(box((0, 2.3, 0), (.74, .56, .46), .1), mixc(ORG, INK, .45), .04).cut(box((0, 2.3, .5), (.62, .45, .14), .1), INK, .02).a(box((0, 2.3, .36), (.58, .41, .05), .05), (.6, 1., .95), .005, glow=True)
    m.a(mir(ell((.24, 2.44, .42), (.13, .1, .03))), INK, .004, glow=True).a(mir(ell((.22, 2.46, .455), (.05, .05, .015))), PINK, .003, glow=True)
    m.a(tube([(-.42, 2.2, .415), (-.2, 2.03, .425), (0, 1.99, .43), (.2, 2.03, .425), (.42, 2.2, .415)], [.03, .08, .1, .08, .03]), INK, .004, glow=True)
    for i in range(7): m.a(box((-.3+.1*i, 2.06+.02*abs(i-3), .47), (.035, .04, .02), .01), (1, 1, 1), .002, glow=True)
    m.a(cone((.1, 2.8, 0), (.6, 3.15, -.1), .035, .02), STEEL, .02).a(cone((-.1, 2.8, 0), (-.6, 3.15, -.1), .035, .02), STEEL, .02).a(mir(ell((.6, 3.12, -.1), .07)), RED, .01, glow=True)
    m.a(tube([(.42, 1.45, 0), (.9, 1.2, .3), (.95, 1.6, .7)], [.15, .12, .1]), S, .06, limb=.4).a(cone((.95, 1.6, .7), (.92, 1.95, .75), .05, .05), INK, .02, limb=.4).a(ell((.92, 2.02, .76), .12), STEEL, .01, limb=.4)
    m.a(tube([(-.42, 1.45, 0), (-1., 1.4, .2), (-1.2, 1.9, .5)], [.15, .12, .11]), S, .06, limb=.4)
    for dx in (-.12, -.04, .04, .12): m.a(cone((-1.2+dx, 1.95, .52), (-1.2+dx*2, 2.24, .6), .045, .02), (1, 1, 1), .02, limb=.4)
    for i, a in enumerate(np.linspace(0, 2*np.pi, 8, endpoint=False)+.39): m.a(tube([(.15*np.sin(a), .85, .15*np.cos(a)), (.75*np.sin(a), 1.05, .7*np.cos(a)), (1.1*np.sin(a), .4, 1.*np.cos(a)), (1.25*np.sin(a), .02, 1.1*np.cos(a))], [.13, .1, .08, .04]), INK if i % 2 else mixc(VIO, INK, .4), .05, limb=.8)
    return m
# ================= NEW PLACES =================
@reg
def womb():
    m = M((-.6, 0, -.6), (.6, .8, .6), 1300, 60)
    m.a(ell((0, .28, 0), (.4, .34, .4)), PINK, .06).a(ring(curl((0, .15, .3), (0, .1, 1), .34, .09, .015, (.9, -.3, 0), 4), 6), GUM, .06)
    return m.eye((0, .4, .1), .24, YEL, (0, 1, .6))
@reg
def blocks():
    m = M((-.9, 0, -.7), (.9, 2.6, .7), 1500, 78)
    for (x, y, z), r, c, d in (((-.3, .42, 0), .42, PINK, LIME), ((.5, .36, .15), .34, CYAN, YEL), ((-.1, 1.2, .02), .36, YEL, RED), ((.05, 1.86, -.02), .29, LIME, VIO)):
        m.a(box((x, y, z), (r, r, r), .05), c, .01).cut(ell((x, y, z+r+.05), (r*.62, r*.62, .1)), d, .01).cut(ell((x, y+r+.05, z), (r*.55, .1, r*.55)), d, .01)
    return m.eye((-.3, .42, .38), .15, RED).a(cone((.05, 2.1, 0), (.12, 2.55, 0), .14, .01), RED, .03)
@reg
def horse():
    m = M((-.7, 0, -1.2), (.7, 2.4, 1.2), 2000, 92)
    m.a(inter(torus((0, 1.75, 0), 1.65, .08, 0), box((0, .2, 0), (1, .55, 2))), RED, .02)
    m.a(ell((0, 1., -.1), (.32, .34, .62)), (1, .95, .9), .06).a(tube([(0, 1.15, .35), (0, 1.6, .6), (0, 1.75, .72)], [.26, .2, .22]), (1, .95, .9), .08).a(tube([(0, 1.74, .72), (0, 1.5, 1.05)], [.2, .13]), (1, .95, .9), .06)
    for z in (.3, -.5): m.a(mir(cone((.2, .85, z), (.28, .18, z*1.35), .12, .08)), (1, .95, .9), .05)
    for i in range(6): m.a(curl((0, 1.95-.13*i, .55-.09*i), (0, .4, -1), .32, .1, .02, (0, .5, 0), 4), PINK if i % 2 else CYAN, .04)
    m.a(curl((0, 1.1, -.65), (0, .4, -1), .7, .14, .01, (0, -1.8, 0), 6), PINK, .05).a(torus((0, 1.05, -.1), .36, .07, 2), YEL, .02)
    return m.eye((.17, 1.78, .8), .1, LIME, (1, .2, .4), mirror=True).a(mir(cone((.1, 1.9, .65), (.16, 2.2, .6), .07, .01)), INK, .03)
@reg
def organ():
    m = M((-1., 0, -.45), (1., 3., .5), 1900, 90)
    m.a(box((0, .3, 0), (.9, .3, .36), .08), mixc(TEAL, INK, .4), .04)
    for i in range(7): x = -.72+.24*i; h = 1.5+1.1*np.exp(-((i-3)/1.8)**2); m.a(cone((x, .3, 0), (x, h, 0), .1, .11), mixc(YEL, TEAL, .35), .02).cut(ell((x, h, 0), (.07, .16, .07)), INK, .01).cut(ell((x, .82, .12), (.045, .09, .06)), INK, .01)
    return m.a(mir(curl((.8, .3, .2), (.6, 1, .3), .9, .12, .015, (-.8, .5, .3), 6)), PINK, .05).eye((0, .34, .3), .15, PINK)
@reg
def coral():
    m = M((-1.1, 0, -.8), (1.1, 2.5, .8), 2000, 84)
    for i, (x, z, a, l, c) in enumerate(((0, 0, 0, 1.6, PINK), (.3, .1, .8, 1.3, ORG), (-.3, .1, -.8, 1.35, PINK), (.1, -.25, .4, 1.1, VIO), (-.15, .3, -.3, .9, ORG))):
        m.a(curl((x, 0, z), (a, 1, 0), l*1.25, .24, .09, (-a*.6, .2, 0), 6), c, .1).a(curl((x+a*.3, l*.55, z), (a+.9, 1, .2), l*.6, .13, .06, (-.6, .4, 0), 5), c, .07).a(curl((x+a*.35, l*.7, z), (a-.9, 1, -.2), l*.55, .12, .06, (.6, .4, 0), 5), c, .07)
    return m.a(ring(ell((0, .1, .5), .16), 6), mixc(TEAL, INK, .3), .08)
@reg
def tv():
    m = M((-.85, 0, -.6), (.85, 2.15, .65), 1900, 80)
    m.a(box((0, .85, 0), (.7, .56, .44), .08), mixc(INK, VIO, .35), .03).cut(box((-.1, .87, .48), (.5, .42, .14), .1), INK, .02).a(box((-.1, .87, .35), (.47, .39, .05), .05), (.6, 1., .95), .005, glow=True).eye((-.1, .87, .27), .2, PINK)
    m.a(ell((.56, 1.05, .44), .06), YEL, .01).a(ell((.56, .85, .44), .06), RED, .01).a(cone((.05, 1.4, 0), (.5, 2.1, 0), .03, .02), STEEL, .01).a(cone((-.05, 1.4, 0), (-.5, 2.1, 0), .03, .02), STEEL, .01)
    return m.a(mir(cone((.45, .35, .2), (.6, 0, .35), .07, .05)), STEEL, .03).a(mir(cone((.45, .35, -.2), (.6, 0, -.35), .07, .05)), STEEL, .03).a(curl((-.3, .5, -.4), (-1, -1, 0), .6, .05, .04, (.8, .6, .8), 6), LIME, .02)
@reg
def pylon():
    m = M((-1.1, 0, -.5), (1.1, 3.2, .5), 1900, 92); C = mixc(INK, STEEL, .45)
    m.a(mir(cone((.5, 0, .25), (.08, 2.7, .04), .07, .05)), C, .03).a(mir(cone((.5, 0, -.25), (.08, 2.7, -.04), .07, .05)), C, .03).a(cone((0, 2.5, 0), (0, 3.1, 0), .08, .01), C, .02)
    for y, w in ((.5, .43), (1.1, .34), (1.7, .24)): m.a(cone((-w, y, 0), (w, y+.5, 0), .045, .045), C, .02).a(cone((w, y, 0), (-w, y+.5, 0), .045, .045), C, .02)
    m.a(cone((-.95, 2.3, 0), (.95, 2.3, 0), .06, .06), C, .02)
    for x in (-.9, -.45, .45, .9): m.a(curl((x, 2.28, 0), (0, -1, .1), 1.1, .045, .03, (x*.5, .2, .2), 5), LIME if x > 0 else PINK, .02)
    return m.a(mir(ell((.9, 2.42, 0), .1)), RED, .01, glow=True).eye((0, 2.42, .08), .2, CYAN)
@reg
def stranger():
    m = M((-.9, 0, -.7), (.9, 2.9, .8), 3200, 96)
    m.a(cone((0, 0, 0), (0, 1.9, 0), .6, .28), INK, .1).a(ell((0, 2.15, .02), (.42, .52, .4)), INK, .1).a(cone((0, 2.5, -.1), (.12, 2.85, -.3), .2, .02), INK, .08).cut(ell((0, 2.08, .36), (.3, .38, .24)), (.02, .0, .04), .03)
    m.a(mir(ell((.13, 2.22, .28), (.07, .05, .04))), YEL, .005, glow=True).a(tube([(-.22, 2.02, .27), (-.1, 1.9, .31), (.1, 1.9, .31), (.22, 2.02, .27)], [.02, .055, .055, .02]), (1, 1, 1), .005, glow=True)
    m.a(ring(cone((0, 0, .58), (0, 1.5, .33), .08, .04), 9), VIO, .06)
    return m.a(mir(tube([(.35, 1.5, 0), (.65, 1.1, .3), (.35, 1.05, .62)], [.15, .13, .08])), INK, .06).a(mir(tube([(.33, 1.05, .64), (.2, 1.12, .7), (.08, 1.05, .74)], [.05, .04, .02])), BONE, .02).a(ell((0, 1.12, .7), .12), PINK, .01, glow=True)
def run(n): return R[n]().build(n)
if __name__ == "__main__":
    os.environ["OMP_NUM_THREADS"] = "1"; names = sys.argv[1:] or list(R)
    with Pool(4) as p:
        for l in p.imap_unordered(run, names): print(l, flush=True)
