#!/usr/bin/env python3
"""Synthesises all music stems (150 BPM phrygian dark tekno, 16 bars, sample-locked) and sound effects."""
import numpy as np, soundfile as sf, os, sys
from scipy.signal import butter, sosfilt, fftconvolve
from multiprocessing import Pool
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../game/assets/audio"); SR = 44100
def t_(d): return np.arange(int(d*SR))/SR
def filt(x, f, k='low', o=2): return sosfilt(butter(o, np.clip(np.array(f)/(SR/2), 1e-4, .98), k, output='sos'), x)
def nz(n, s=0): return np.random.RandomState(s).uniform(-1, 1, n)
def saw(f, t, ph=0): return 2*((f*t+ph) % 1)-1
def sweep(f0, f1, d, c=6.): t = t_(d); f = f1+(f0-f1)*np.exp(-t*c/d); return np.sin(2*np.pi*np.cumsum(f)/SR), t
def drive(x, g): return np.tanh(x*g)
def mid(m): return 440*2**((m-69)/12)
def verb(x, d=1.6, w=.3, s=1): n = int(d*SR); ir = nz(n, s)*np.exp(-np.arange(n)/SR*5/d); ir = filt(ir, [250, 5000], 'band'); y = fftconvolve(x, ir)*w/np.sqrt((ir**2).sum()); y[:len(x)] += x; return y
def norm(x, p=.9): return x/np.max(np.abs(x))*p
BPM = 150; B = 60/BPM; BARS = 16; N = int(round(BARS*4*B*SR)); PHR = [0, 1, 3, 5, 7, 8, 10]
def put(buf, x, at, g=1.):
    i = int(at*SR) % N; x = x*g
    while len(x): n = min(len(x), N-i); buf[i:i+n] += x[:n]; x = x[n:]; i = 0   # tails wrap so the loop is seamless
def cyc(f): return round(f*N/SR)*SR/N
def drone(_):
    t = np.arange(N)/SR; o = np.zeros((N, 2)); r = np.random.RandomState(3)
    for m, g in ((28, .5), (35, .28), (40, .22), (41, .1), (47, .1)):
        for ch in (0, 1):
            f = cyc(mid(m)*(1+(ch-.5)*.004)); lf = .55+.45*np.sin(2*np.pi*t*(2+m % 3)*SR/N+ch*1.7+m)
            o[:, ch] += g*lf*filt(saw(f, t)+saw(cyc(f*1.005), t, .3), 260+m*7)
    for i in range(22):   # detuned music-box / bell hallucinations
        d = 2.6; tt = t_(d); m = 64+r.choice(PHR)+12*r.randint(0, 2); f = mid(m); x = np.sin(2*np.pi*f*tt+3*np.exp(-tt*3)*np.sin(2*np.pi*f*2.76*tt))*np.exp(-tt*2.2); x = verb(x, 2.4, .8, i)
        at = r.randint(0, BARS*8)*B/2; put(o[:, 0], x, at, .05*(1+r.rand())); put(o[:, 1], x, at+.013, .05*(1+r.rand()))
    for i in range(5):    # reversed breaths
        d = 3.; x = filt(nz(int(d*SR), i), [300, 1400], 'band')*np.linspace(0, 1, int(d*SR))**3; at = (i*12+5)*B; put(o[:, i % 2], x, at, .3)
    return o*.62
def drums(_):
    o = np.zeros((N, 2)); r = np.random.RandomState(5)
    k, tt = sweep(230, 47, .34, 22); k = drive(k*np.exp(-tt*8)*1.5+.25*nz(len(tt))*np.exp(-tt*180), 2.6)*np.minimum(1, (tt[-1]-tt)*60)
    h = filt(nz(int(.05*SR), 1), 7500, 'high')*np.exp(-t_(.05)*70); oh = filt(nz(int(.16*SR), 2), 6500, 'high')*np.exp(-t_(.16)*17)
    cl = filt(nz(int(.25*SR), 3), [900, 5200], 'band')*np.exp(-t_(.25)*17); cl = verb(cl, .7, .4)
    mono = np.zeros(N); duck = np.ones(N); acid = np.zeros(N); bass = np.zeros(N)
    for b in range(BARS*4):
        put(mono, k, b*B, .82); i = int(b*B*SR); n = int(.24*SR); duck[i:i+n] = np.minimum(duck[i:i+n], np.linspace(.12, 1, n)[:len(duck[i:i+n])])
        put(o[:, 0], oh, (b+.5)*B, .26); put(o[:, 1], oh, (b+.5)*B, .3)
        if b % 2: put(mono, cl, b*B, .42)
        for q in range(4): put(o[:, q % 2], h, (b+q/4)*B, .1+.1*r.rand())
        if b % 16 == 15:
            for q in range(4): put(mono, k, (b+q/4)*B, .35)
        for q in (1, 2, 3):
            tt = t_(B/4*.95); f = mid(28+(1 if (b//16) % 2 and b % 16 > 11 else 0)); x = filt(drive(saw(f, tt)+.5*np.sin(2*np.pi*f*tt), 1.8), 330)*np.minimum(1, (tt[-1]-tt)*250)*np.minimum(1, tt*400); put(bass, x, (b+q/4)*B, .55)
    pat = [0, 0, 12, 0, 1, 0, 10, 12, 0, 3, 0, 13, 0, 0, 8, 1]
    for s in range(BARS*16):
        if s % 16 in (3, 9) or (s//64) % 4 == 0 and s % 2: continue
        d = B/4*(1.7 if s % 5 == 0 else .9); tt = t_(d); f = mid(40+pat[s % 16]); cf = 420+2300*(.5-.5*np.cos(2*np.pi*s/(BARS*8)))*(1.5 if s % 3 == 0 else .7)
        x = saw(f, tt); e = np.exp(-tt*9); lo, hi = filt(x, 260), filt(x, cf); bp = filt(x, [max(100, cf*.86), cf*1.14], 'band', 1); put(acid, drive((lo*(1-e)+hi*e)+bp*e*2.6, 2.4)*np.minimum(1, (tt[-1]-tt)*200), s*B/4, .19)
    for c in (0, 1): o[:, c] += mono+(bass+np.roll(acid, c*330))*duck
    return np.tanh(o*.95)*.72
def peak(_):
    o = np.zeros((N, 2)); r = np.random.RandomState(9); lead = np.zeros(N); perc = np.zeros(N); duck = np.ones(N)
    rd = filt(nz(int(.22*SR), 7), [5200, 11000], 'band')*np.exp(-t_(.22)*11)
    for b in range(BARS*4):
        i = int(b*B*SR); n = int(.2*SR); duck[i:i+n] = np.linspace(.15, 1, n)[:len(duck[i:i+n])]
        put(o[:, 0], rd, b*B, .2); put(o[:, 1], rd, (b+.5)*B, .2)
        for q, g in ((.75, .5), (.25, .25), (.5, .16)):
            x, tt = sweep(420+80*r.rand(), 130, .11, 7); put(perc, drive(x*np.exp(-tt*25), 2), (b+q)*B, g*.6)
    seq = [(0, 0, 3), (3, 1, 1), (4, 0, 2), (6, 8, 2), (8, 7, 3), (11, 5, 1), (12, 3, 2), (14, 1, 2)]
    for bar in range(0, BARS, 2):
        for s, m, l in seq:
            d = l*B/2*1.02; tt = t_(d); f = mid(52+m+(12 if bar % 8 == 6 else 0))*(1+.035*np.exp(-tt*22)); ph = np.cumsum(f)/SR
            x = sum(2*((ph*dt+j*.37) % 1)-1 for j, dt in enumerate((.988, .995, 1, 1.006, 1.013, .5)))/6; x = drive(filt(x, 2600)*1.7, 2.2)*np.minimum(1, (tt[-1]-tt)*60)*np.minimum(1, tt*200); put(lead, x, (bar*4+s/2)*B, .3)
    lv = verb(np.concatenate([lead, lead]), 1.3, .3)[N:2*N]
    for c in (0, 1): o[:, c] += np.roll(lv*duck, c*620)+perc
    return np.tanh(o)*.62
def box(_): # a music box that has been left running for years
    o = np.zeros((N, 2)); mel = [76, 0, 77, 79, 76, 0, 71, 0, 72, 0, 74, 72, 71, 0, 67, 0, 76, 0, 77, 79, 83, 0, 81, 79, 77, 0, 76, 74, 76, 0, 0, 0]
    for bar in range(BARS*2):
        for s in range(4):
            i = bar*4+s; m = mel[i % 32]
            if not m: continue
            if (i//32) % 4 == 3: m += (0, 0, -1, 0, 1)[i % 5]
            tt = t_(1.5); f = mid(m)*(1+.006*np.sin(i*1.7)); x = (np.sin(2*np.pi*f*tt)+.45*np.sin(2*np.pi*f*3.01*tt)*np.exp(-tt*9)+.25*np.sin(2*np.pi*f*5.4*tt)*np.exp(-tt*16))*np.exp(-tt*4.2); x = verb(x, 1.8, .45, 3)
            put(o[:, 0], x, i*B/2+.004*(i % 3), .2+.08*(i % 2)); put(o[:, 1], x, i*B/2+.011, .28-.08*(i % 2))
            if s == 0: y = np.sin(2*np.pi*mid(m-24)*tt)*np.exp(-tt*3); put(o[:, 0], y, i*B/2, .1); put(o[:, 1], y, i*B/2, .1)
    return np.tanh(o)*.75
def sfx():
    S = {}; T = t_
    x, t = sweep(900, 300, .06); S['tap'] = x*np.exp(-t*60)
    S['card'] = filt(nz(int(.13*SR), 1), [1500, 7000], 'band')*np.exp(-T(.13)*28)
    x, t = sweep(300, 900, .12, 3); S['pick'] = x*np.exp(-t*20)*.7+S['card'][:len(x)]*.6
    x, t = sweep(260, 48, .42, 9); w = filt(nz(len(t), 4), [200, 1100], 'band')*np.exp(-t*13)*(1+np.sin(2*np.pi*31*t)); S['place'] = drive(x*np.exp(-t*8)*1.3+w*.9, 1.8)
    t = T(.5); f = 330; S['bond'] = drive((saw(f, t)+saw(f*1.503, t))*np.exp(-t*9)*.6+filt(nz(len(t), 5), 4000, 'high')*np.exp(-t*30)*.6+np.sin(2*np.pi*f*2*t)*np.exp(-t*6)*.5, 1.4)
    x, t = sweep(800, 90, .25, 5); S['cut'] = drive(x*np.exp(-t*12)+nz(len(t), 6)*np.exp(-t*40)*.8, 1.6)
    t = T(1.7); ch = sum(np.sin(2*np.pi*mid(m)*t*(1+.003*np.sin(2*np.pi*5*t+m)))+.4*saw(mid(m)*1.002, t) for m in (52, 59, 64, 65, 71)); S['seal'] = verb(filt(ch, 2600)*np.minimum(1, t*7)*np.exp(-t*2.3)/5, 1.6, .7)
    x, t = sweep(160, 26, 1.5, 7); S['awaken'] = verb(drive(x*np.exp(-t*2.6)*2+filt(nz(len(t), 7), 1500)*np.exp(-t*5)*1.6+saw(mid(41), t)*np.exp(-t*3)*.4, 2.5), 1.6, .4)
    x, t = sweep(2400, 500, .13, 5); S['gaze'] = (x+.5*np.sign(x))*np.exp(-t*24)
    t = T(.17); S['bite'] = drive(filt(nz(len(t), 8), [250, 2200], 'band')*(np.exp(-t*60)+1.1*np.exp(-np.abs(t-.075)*90))*2.2+np.sin(2*np.pi*95*t)*np.exp(-t*22), 2)
    x, t = sweep(1700, 700, .09, 4); S['thorn'] = filt(nz(len(t), 9), 3000, 'high')*np.exp(-t*45)*.8+x*np.exp(-t*45)*.6
    t = T(1.2); S['bell'] = sum(np.sin(2*np.pi*230*r*t)*np.exp(-t*(2.4+i*1.7))*g for i, (r, g) in enumerate(((.5, .6), (1, 1), (1.19, .6), (1.5, .45), (2.02, .4), (2.7, .3))))
    x, t = sweep(70, 210, .55, 2); S['void'] = drive(x*np.sin(np.pi*t/t[-1])**.7+filt(nz(len(t), 10), 700)*np.exp(-t*6), 1.8)
    t = T(.32); S['ichor'] = np.sin(2*np.pi*1245*t)*np.exp(-t*20)+np.where(t > .06, np.sin(2*np.pi*1865*t)*np.exp(-(t-.06)*14), 0)
    x, t = sweep(520, 150, .15, 6); S['pop'] = drive(x*np.exp(-t*20)+filt(nz(len(t), 11), [400, 3000], 'band')*np.exp(-t*34)*1.2, 1.6)
    t = T(.9); f = 190-90*t+14*np.sin(2*np.pi*23*t); ph = np.cumsum(f)/SR; S['hurt'] = verb(drive((2*(ph % 1)-1+2*((ph*1.06) % 1)-1)*np.exp(-t*3.6), 3), .9, .35)
    t = T(2.); f = 62+34*np.sin(np.pi*t/2)**2+7*np.sin(2*np.pi*17*t); ph = np.cumsum(f)/SR; g = 2*(ph % 1)-1+2*((ph*1.51) % 1)-1+nz(len(t), 12)*.5; S['roar'] = verb(drive(filt(g, [70, 1700], 'band')*np.minimum(1, t*9)*np.minimum(1, (2-t)*1.6), 4), 1.8, .5)
    x, t = sweep(1500, 60, .9, 3); S['rite'] = verb(drive(x*np.exp(-t*4)+filt(nz(len(t), 13), 900)*np.exp(-t*4.5)*1.8, 2.4), 1., .35)
    def arp(ns, d, dec): 
        o = np.zeros(int((len(ns)*d+1.4)*SR)); tt = T(1.2)
        for i, m in enumerate(ns): a = int(i*d*SR); o[a:a+len(tt)] += np.sin(2*np.pi*mid(m)*tt+2*np.exp(-tt*6)*np.sin(2*np.pi*mid(m)*2*tt))*np.exp(-tt*dec)
        return verb(o, 1.4, .5)
    S['reward'] = arp([64, 71, 76, 77, 83], .075, 5); S['win'] = arp([52, 59, 64, 65, 71, 76, 77, 83, 88], .13, 2.6)
    t = T(2.6); S['lose'] = verb(drive(sum(saw(mid(m)*2**(-t*.5), t) for m in (40, 46, 52, 53))*.3*np.exp(-t*1.3), 2), 2., .5)
    S['wave'] = verb(drive((saw(mid(40), T(1.2))+saw(mid(47), T(1.2)*1.004)+saw(mid(41), T(1.2)))*.4*np.minimum(1, T(1.2)*30)*np.exp(-T(1.2)*2.6), 2.4), 1.4, .5)
    x, t = sweep(60, 420, 1.3, -3); S['power'] = verb(drive((x*.8+saw(mid(40), t)*.5+saw(mid(47), t)*.5+filt(nz(len(t), 21), 2500)*.7)*np.minimum(1, t*3.5)*np.exp(-np.maximum(0, t-.32)*4), 3), 1.6, .5)
    S['truth'] = arp([52, 64, 71, 77, 76, 83, 88, 89, 95], .085, 2.2)
    t = T(.4); S['static'] = filt(nz(len(t), 22), [900, 8000], 'band')*(np.sin(2*np.pi*43*t) > 0)*np.exp(-t*7)+.3*np.sign(np.sin(2*np.pi*1180*t))*np.exp(-t*26)
    t = T(.7); S['splash'] = filt(nz(len(t), 23), [300, 2600], 'band')*np.minimum(1, t*30)*np.exp(-t*6)+.35*np.sin(2*np.pi*(300+500*t)*t)*np.exp(-t*13)
    t = T(.7); S['spring'] = np.sin(2*np.pi*np.cumsum(260+190*np.sin(2*np.pi*(9+14*t)*t))/SR)*np.exp(-t*5)
    S['coin'] = arp([88, 95, 100], .05, 9)
    S['deny'] = drive(saw(98, T(.16))*np.exp(-T(.16)*14), 2)
    for k, v in S.items(): v = norm(v, .85); v[-300:] *= np.linspace(1, 0, 300); sf.write(f"{OUT}/{k}.wav", v.astype(np.float32), SR, subtype='PCM_16')
def job(n):
    if n == 'sfx': sfx()
    else: 
        x = {'drone': drone, 'drums': drums, 'peak': peak, 'box': box}[n](0); sf.write(f"/tmp/{n}.wav", x, SR); os.system(f"ffmpeg -y -loglevel error -i /tmp/{n}.wav -c:a libvorbis -q:a 4 {OUT}/m_{n}.ogg && rm /tmp/{n}.wav"); return n, float(np.abs(x).max()), float(np.sqrt((x**2).mean()))
if __name__ == "__main__":
    with Pool(4) as p: print(p.map(job, sys.argv[1:] or ['drums', 'peak', 'drone', 'box', 'sfx'], 1))
