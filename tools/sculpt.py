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
def run(n): return R[n]().build(n)
if __name__ == "__main__":
    os.environ["OMP_NUM_THREADS"] = "1"; names = sys.argv[1:] or list(R)
    with Pool(4) as p:
        for l in p.imap_unordered(run, names): print(l, flush=True)
