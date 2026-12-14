#!/usr/bin/env python3
"""Renders Pop Ronin's sound effects and music.

Run from the repo root:  python3 tools/make_audio.py
Needs: numpy, and ffmpeg on the PATH (for the .ogg music files).

Everything is synthesized from scratch, so there are no sample licenses to
worry about. Sound effects go to godot/audio/sfx/*.wav, music loops to
godot/audio/music/*.ogg (each file loops seamlessly).
"""
import os, subprocess, wave
import numpy as np

SR = 44100
ROOT = os.path.join(os.path.dirname(__file__), '..', 'godot', 'audio')
rng = np.random.default_rng(42)


# ------------------------------------------------------------ building blocks
def env_exp(n, attack=.008, vol=1.0):
    t = np.arange(n) / SR
    a = np.minimum(1, t / max(attack, 1e-4))
    dec = np.exp(np.log(1e-4) * t / (n / SR))
    return vol * a * dec


def osc(freq, n, kind='square', slide=None, max_h=40):
    """Band-limited oscillator (additive), with optional exponential pitch slide."""
    t = np.arange(n) / SR
    dur = n / SR
    if slide:
        f = freq * (max(slide, 20) / freq) ** (t / dur)
    else:
        f = np.full(n, float(freq))
    ph = 2 * np.pi * np.cumsum(f) / SR
    if kind == 'sine':
        return np.sin(ph)
    out = np.zeros(n)
    fmax = np.max(f)
    for h in range(1, max_h + 1):
        if fmax * h > SR * .45:
            break
        if kind == 'square':
            if h % 2 == 0:
                continue
            out += np.sin(ph * h) / h
        elif kind == 'saw':
            out += np.sin(ph * h) / h * (-1) ** (h + 1)
        elif kind == 'triangle':
            if h % 2 == 0:
                continue
            out += np.sin(ph * h) / (h * h) * (-1) ** ((h - 1) // 2)
    norm = {'square': 4 / np.pi, 'saw': 2 / np.pi, 'triangle': 8 / np.pi ** 2}[kind]
    return out * norm * .8


def onepole(x, cutoff, kind='low'):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x); z = 0.0
    for i in range(len(x)):
        z = (1 - a) * x[i] + a * z
        y[i] = z
    return y if kind == 'low' else x - y


def noise(n, cutoff=2000, kind='low', vol=1.0):
    x = rng.uniform(-1, 1, n)
    if kind == 'band':
        x = onepole(onepole(x, cutoff * 1.6, 'low'), cutoff * .6, 'high') * 2.2
    elif kind == 'high':
        x = onepole(x, cutoff, 'high')
    else:
        x = onepole(x, cutoff, 'low') * (1 + 3000 / max(cutoff, 200) * .15)
    return x * vol


def place(buf, sig, at):
    i = int(at * SR)
    if i >= len(buf):
        return
    j = min(len(buf), i + len(sig))
    buf[i:j] += sig[:j - i]


def tone(buf, f, dur, kind='square', vol=.2, slide=None, at=0.0):
    n = int(dur * SR)
    place(buf, osc(f, n, kind, slide) * env_exp(n, vol=vol), at)


def nz(buf, dur, vol=.2, cutoff=2000, at=0.0, kind='low'):
    n = int(dur * SR)
    place(buf, noise(n, cutoff, kind) * env_exp(n, .003, vol), at)


def reverb_ir(seconds=1.6, decay=3.0, stereo=False):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    e = np.exp(-decay * t)
    if stereo:
        return [onepole(rng.normal(0, 1, n), 6000) * e for _ in range(2)]
    return onepole(rng.normal(0, 1, n), 6000) * e


def convolve(x, ir):
    n = len(x) + len(ir) - 1
    N = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(ir, N), N)[:n]


def write_wav(path, x, stereo=False):
    x = np.asarray(x)
    peak = np.max(np.abs(x)) or 1
    if peak > .98:
        x = x / peak * .98
    data = (x * 32767).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(2 if stereo else 1)
        w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(data.T.tobytes() if stereo else data.tobytes())


# ------------------------------------------------------------ sound effects
def sfx_all():
    d = os.path.join(ROOT, 'sfx'); os.makedirs(d, exist_ok=True)
    small_ir = reverb_ir(.5, 9)
    S = {}

    def mk(name, dur, fn, wet=.18):
        b = np.zeros(int(dur * SR))
        fn(b)
        out = b + convolve(b, small_ir)[:len(b)] * wet * .2
        S[name] = out

    mk('shoot', .3, lambda b: (tone(b, 420, .13, 'saw', .22, 1500), nz(b, .05, .15, 6000, 0, 'high'), tone(b, 900, .08, 'sine', .1, 2400)))
    mk('laser', .15, lambda b: (tone(b, 1500, .07, 'square', .14, 500), tone(b, 3000, .04, 'sine', .05, 900)))
    for s, f in enumerate([980, 760, 560, 400, 280]):
        mk(f'pop{s}', .45, lambda b, f=f, s=s: (tone(b, f, .2, 'triangle', .5, f * .35), tone(b, f * 1.5, .08, 'sine', .25, f * 3),
                                                  nz(b, .12, .25, 3500), tone(b, f * .5, .25, 'sine', .25 + s * .06, f * .2)))
    mk('armor', .3, lambda b: (tone(b, 240, .12, 'square', .3, 160), nz(b, .1, .35, 7000, 0, 'high'), tone(b, 1800, .15, 'sine', .08, 1700)))
    mk('boom', 1.0, lambda b: (nz(b, .6, .9, 700), tone(b, 110, .45, 'sine', .9, 35), nz(b, .25, .35, 3000)), .4)
    mk('power', .6, lambda b: [tone(b, 523 * 2 ** (n / 12), .13, 'square', .14, None, i * .055) for i, n in enumerate([0, 4, 7, 12, 16])])
    mk('coin', .3, lambda b: (tone(b, 1320, .06, 'square', .1), tone(b, 1980, .14, 'square', .1, None, .05)))
    mk('hurt', .7, lambda b: (tone(b, 320, .45, 'saw', .45, 55), nz(b, .35, .45, 1100)), .3)
    mk('dash', .35, lambda b: (nz(b, .2, .4, 2200, 0, 'band'), tone(b, 260, .16, 'sine', .18, 950)))
    mk('combo', .2, lambda b: (tone(b, 660, .09, 'square', .1), tone(b, 1320, .05, 'sine', .05)))
    mk('clear', 1.0, lambda b: [tone(b, 392 * 2 ** (n / 12), .28, 'square', .14, None, i * .08) for i, n in enumerate([0, 4, 7, 12, 16, 19, 24])], .4)
    mk('over', 1.3, lambda b: [tone(b, 262 * 2 ** (n / 12), .4, 'triangle', .36, None, i * .2) for i, n in enumerate([12, 7, 3, 0])], .4)
    mk('shield', .45, lambda b: tone(b, 380, .32, 'sine', .32, 1300))
    mk('warp', .9, lambda b: (tone(b, 900, .7, 'sine', .24, 160), tone(b, 450, .7, 'triangle', .1, 80)))
    mk('freeze', .5, lambda b: [tone(b, 1200 * 2 ** (n / 12), .18, 'triangle', .12, None, i * .04) for i, n in enumerate([0, 7, 14, 21])])
    mk('thunder', 1.8, lambda b: (nz(b, 1.3, .65, 420), nz(b, .2, .3, 3000)), .5)
    mk('boss_hit', .25, lambda b: (tone(b, 170, .14, 'square', .28, 90), nz(b, .1, .3, 2200)))
    mk('spit', .35, lambda b: (tone(b, 200, .25, 'saw', .2, 600), nz(b, .1, .1, 1200)))
    mk('tick', .08, lambda b: tone(b, 880, .04, 'square', .08))
    mk('ready', .2, lambda b: tone(b, 523, .12, 'square', .14))
    mk('go', .4, lambda b: (tone(b, 1046, .25, 'square', .16), tone(b, 523, .25, 'triangle', .1)))
    mk('slam', 1.0, lambda b: (nz(b, .5, .9, 400), tone(b, 70, .6, 'sine', 1.0, 30)), .4)
    mk('ui_click', .12, lambda b: (tone(b, 1400, .05, 'sine', .25, 900), nz(b, .02, .06, 8000, 0, 'high')))
    mk('ui_back', .15, lambda b: tone(b, 900, .08, 'sine', .25, 500))
    mk('unlock', 1.0, lambda b: [tone(b, 659 * 2 ** (n / 12), .35, 'triangle', .22, None, i * .07) for i, n in enumerate([0, 7, 12, 16, 19, 24])], .5)
    mk('buy', .4, lambda b: (tone(b, 1568, .08, 'square', .1), tone(b, 2093, .2, 'square', .1, None, .07), nz(b, .1, .05, 9000, 0, 'high')))
    mk('star', .6, lambda b: (tone(b, 1760, .3, 'sine', .22), tone(b, 2637, .25, 'sine', .1, None, .05)), .5)
    mk('denied', .3, lambda b: (tone(b, 200, .18, 'square', .14), tone(b, 150, .2, 'square', .14, None, .1)))
    mk('whoosh', .6, lambda b: nz(b, .5, .3, 1500, 0, 'band'))
    for k, v in S.items():
        write_wav(os.path.join(d, k + '.wav'), v)
    print('sfx:', len(S))


# ------------------------------------------------------------ music
def mf(m):
    return 440 * 2 ** ((m - 69) / 12)


SONGS = {
    'menu':     dict(bpm=100, root=57, prog=[0, -4, 3, -2], arp=[0, 7, 12, 16, 19, 16, 12, 7], pad=True, lead=True, drums='soft'),
    'neon':     dict(bpm=118, root=57, prog=[0, -4, -2, -5], arp=[0, 7, 12, 15, 12, 7, 3, 7], pad=True, lead=True, drums='full'),
    'crystal':  dict(bpm=96, root=62, prog=[0, 5, -2, 3], arp=[0, 4, 7, 11, 14, 11, 7, 4], pad=True, lead=True, drums='soft'),
    'sunfall':  dict(bpm=108, root=60, prog=[0, -3, 5, -5], arp=[0, 7, 9, 12, 16, 12, 9, 7], pad=True, lead=True, drums='full'),
    'abyss':    dict(bpm=92, root=55, prog=[0, 3, -4, -2], arp=[0, 3, 7, 10, 14, 10, 7, 3], pad=True, lead=False, drums='soft'),
    'ember':    dict(bpm=132, root=52, prog=[0, 1, 0, -2], arp=[0, 7, 12, 13, 12, 7, 6, 7], pad=False, lead=True, drums='full'),
    'storm':    dict(bpm=144, root=50, prog=[0, 1, -4, -2], arp=[0, 12, 7, 15, 12, 19, 15, 12], pad=True, lead=True, drums='full'),
    'sakura':   dict(bpm=104, root=61, prog=[0, -5, -3, 2], arp=[0, 5, 7, 12, 14, 12, 7, 5], pad=True, lead=True, drums='soft'),
    'frost':    dict(bpm=112, root=59, prog=[0, -3, -5, 2], arp=[0, 7, 11, 14, 19, 14, 11, 7], pad=True, lead=True, drums='full'),
    'boss':     dict(bpm=156, root=50, prog=[0, 1, -4, -2], arp=[0, 12, 7, 15, 12, 19, 15, 12], pad=True, lead=True, drums='boss'),
}


def drum_kit():
    k = {}
    n = int(.35 * SR); t = np.arange(n) / SR
    f = 150 * (40 / 150) ** np.minimum(1, t / .12)
    k['kick'] = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9) + noise(n, 3000) * np.exp(-t * 60) * .15
    n = int(.22 * SR); t = np.arange(n) / SR
    k['snare'] = noise(n, 1800, 'band') * np.exp(-t * 18) * .8 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 25) * .4
    n = int(.05 * SR); t = np.arange(n) / SR
    k['hat'] = noise(n, 7500, 'high') * np.exp(-t * 80) * .5
    n = int(.3 * SR); t = np.arange(n) / SR
    k['open'] = noise(n, 6500, 'high') * np.exp(-t * 14) * .3
    n = int(.6 * SR); t = np.arange(n) / SR
    k['clap'] = sum(noise(n, 1400, 'band') * np.exp(-np.maximum(t - d, 0) * 30) * (t >= d) for d in (0, .012, .024)) * .4
    return k


def render_song(name, s):
    spb = 60 / s['bpm'] / 4  # seconds per 16th
    bars = 8
    loop_len = bars * 16 * spb
    total = loop_len * 3
    n = int(total * SR) + SR * 2
    L = np.zeros(n); R = np.zeros(n)
    dry_pad = np.zeros(n)
    kit = drum_kit()
    rs = np.random.default_rng(abs(hash(name)) % 2 ** 31)
    lead_notes = [int(rs.integers(0, 8)) for _ in range(32)]
    scale = s['arp']
    for rep in range(3):
        for step in range(bars * 16):
            at = rep * loop_len + step * spb
            st = step % 16; bar = step // 16
            ch = s['root'] + s['prog'][bar % 4]
            dr = s['drums']
            # drums
            if st % 4 == 0 and (dr != 'soft' or st in (0, 8)):
                for b in (L, R):
                    place(b, kit['kick'] * .9, at)
            if st in (4, 12):
                for b in (L, R):
                    place(b, (kit['snare'] if dr != 'soft' else kit['clap']) * .55, at)
            if st % 2 == 1:
                pan = .3 if (st // 2) % 2 else -.3
                place(L, kit['hat'] * .35 * (1 - pan), at); place(R, kit['hat'] * .35 * (1 + pan), at)
            if dr == 'boss' and st % 2 == 0:
                place(L, kit['hat'] * .2, at); place(R, kit['hat'] * .2, at)
            if dr != 'soft' and st == 14 and bar % 2 == 1:
                place(L, kit['open'] * .3, at); place(R, kit['open'] * .3, at)
            # bass
            if st % 4 == 0 or st % 8 == 3:
                nn = int(.22 * SR)
                sig = osc(mf(ch - 24), nn, 'saw', max_h=12) * env_exp(nn, .005, .32) + osc(mf(ch - 24), nn, 'sine') * env_exp(nn, .005, .3)
                place(L, sig, at); place(R, sig, at)
            # arp with ping-pong delay
            if st % 2 == 0:
                note = ch + scale[(step >> 1) % 8]
                nn = int(.16 * SR)
                sig = osc(mf(note), nn, 'square', max_h=9) * env_exp(nn, .004, .07)
                place(L, sig, at); place(R, sig * .85, at)
                place(R, sig * .45, at + spb * 3); place(L, sig * .25, at + spb * 6)
            # pad chords, slow attack, slightly detuned L/R
            if s['pad'] and st == 0:
                dur = 16 * spb
                nn = int(dur * SR)
                t = np.arange(nn) / SR
                envp = np.minimum(1, t / .5) * np.minimum(1, (dur - t) / .4)
                for iv in (0, 3 if scale[2] in (7,) and 3 in scale else 4, 7, 12):
                    f0 = mf(ch - 12 + iv)
                    place(L, osc(f0 * 1.003, nn, 'saw', max_h=6) * envp * .028, at)
                    place(R, osc(f0 * .997, nn, 'saw', max_h=6) * envp * .028, at)
                    place(dry_pad, osc(f0, nn, 'triangle') * envp * .03, at)
            # lead melody on the second half
            if s['lead'] and bar >= 4 and st % 4 == 0 and rs.random() < .85:
                idx = lead_notes[(bar * 4 + st // 4) % 32]
                note = ch + 12 + scale[idx]
                nn = int(spb * 3.6 * SR)
                t = np.arange(nn) / SR
                vib = 1 + .004 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(1, t / .2)
                f = mf(note) * vib
                ph = 2 * np.pi * np.cumsum(f) / SR
                sig = (np.sin(ph) + .35 * np.sin(2 * ph) + .15 * np.sin(3 * ph)) * env_exp(nn, .02, .085)
                place(L, sig * .8, at); place(R, sig, at)
                place(L, sig * .3, at + spb * 3)
    # reverb
    ir = reverb_ir(2.0, 2.6, stereo=True)
    mixL = L + dry_pad; mixR = R + dry_pad
    wetL = convolve(mixL, ir[0])[:n] * .018
    wetR = convolve(mixR, ir[1])[:n] * .018
    outL = mixL + wetL; outR = mixR + wetR
    a = int(loop_len * SR); b = int(2 * loop_len * SR)
    seg = np.stack([outL[a:b], outR[a:b]])
    seg = np.tanh(seg / (np.max(np.abs(seg)) * .9) * 1.2) * .9
    return seg


def music_all():
    d = os.path.join(ROOT, 'music'); os.makedirs(d, exist_ok=True)
    for name, s in SONGS.items():
        seg = render_song(name, s)
        tmp = os.path.join(d, name + '.tmp.wav')
        write_wav(tmp, seg, stereo=True)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-c:a', 'libvorbis', '-q:a', '6', os.path.join(d, name + '.ogg')], check=True)
        os.remove(tmp)
        print('music', name, round(seg.shape[1] / SR, 1), 's')


if __name__ == '__main__':
    import sys
    what = sys.argv[1:] or ['sfx', 'music']
    if 'sfx' in what:
        sfx_all()
    if 'music' in what:
        music_all()
