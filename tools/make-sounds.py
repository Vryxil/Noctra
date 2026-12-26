#!/usr/bin/env python3
"""NOCTRA's sound set, synthesised from nothing.

One voice for everything: soft struck tones with a few slightly inharmonic
partials, a felt-like attack and a short diffuse room. All of it sits in one
pentatonic mode over D, so any two sounds that overlap still agree.
"""
import sys, wave
from pathlib import Path
import numpy as np

SR = 48000
rng = np.random.default_rng(7)
D, E, A, B, FS = 293.66, 329.63, 440.0, 493.88, 369.99

def tone(f, dur, bright=0.5, attack=0.006, pan=0.0):
    t = np.arange(int(SR * dur)) / SR
    out = np.zeros_like(t)
    for n, (ratio, amp) in enumerate([(1, 1), (2.003, .34), (3.011, .13), (4.17, .06), (5.43, .025)]):
        if f * ratio > 16000: break
        out += amp * (bright ** (n * .8)) * np.exp(-t * (3.4 + n * 3.2) / dur * 1.5) * np.sin(2 * np.pi * f * ratio * t + n)
    out *= 1 - np.exp(-t / attack)
    felt = rng.standard_normal(len(t)) * np.exp(-t * 260)            # the touch itself
    out += .05 * np.convolve(felt, np.ones(24) / 24, "same")
    out[-480:] *= np.linspace(1, 0, 480)
    return np.stack([out * np.sqrt((1 - pan) / 2), out * np.sqrt((1 + pan) / 2)])

def mix(total, *parts):
    buf = np.zeros((2, int(SR * total)))
    for at, gain, s in parts:
        i = int(at * SR); n = min(s.shape[1], buf.shape[1] - i)
        buf[:, i:i + n] += gain * s[:, :n]
    return buf

def room(x, size=.35, wet=.22):
    n = int(SR * size); t = np.arange(n) / SR
    ir = rng.standard_normal((2, n)) * np.exp(-t * 11 / size * .6)
    k = np.ones(18) / 18
    out = np.zeros((2, x.shape[1] + n))
    for c in range(2):
        h = np.convolve(ir[c], k, "same"); h /= np.sqrt((h ** 2).sum())
        L = x.shape[1] + n; F = 1 << (L - 1).bit_length()
        out[c] = np.fft.irfft(np.fft.rfft(x[c], F) * np.fft.rfft(h, F), F)[:L] * wet
        out[c, :x.shape[1]] += x[c]
    out[:, -2400:] *= np.linspace(1, 0, 2400)
    return out

def save(path, x, peak):
    x = x / np.abs(x).max() * 10 ** (peak / 20)
    dither = (rng.random(x.shape) - rng.random(x.shape)) / 32768
    pcm = np.clip((x + dither) * 32767, -32768, 32767).astype("<i2").T.tobytes()
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm)

SET = {
    # two notes leaning up: someone is talking to you
    "mensaje": (-9, lambda: room(mix(.9, (0, .8, tone(A, .55, .45, pan=-.25)), (.095, 1, tone(FS * 2, .75, .4, pan=.25))))),
    # one note and its fifth together: information, nothing to answer
    "sistema": (-11, lambda: room(mix(.8, (0, 1, tone(D * 2, .7, .35)), (.012, .4, tone(A * 2, .5, .3, pan=.3))))),
    # three falling, darker and longer: look now, without alarming the room
    "critico": (-6, lambda: room(mix(1.5, (0, 1, tone(B, .7, .7, .004, -.2)), (.17, 1, tone(A, .7, .7, .004, .2)), (.34, 1.1, tone(D, 1.1, .75, .004))), .5, .26)),
    # a breath: the record changed
    "medios": (-16, lambda: room(mix(.9, (0, .7, tone(E * 2, .8, .2, .05, -.3)), (.05, .6, tone(B * 2, .8, .18, .05, .3))), .5, .4)),
    # barely there: contact
    "tacto": (-24, lambda: mix(.07, (0, 1, tone(D * 4, .06, .25, .0015)))),
    "volumen": (-17, lambda: room(mix(.16, (0, 1, tone(A * 2, .14, .3, .003))), .12, .12)),
    # the door closing softly
    "sesion": (-12, lambda: room(mix(1.2, (0, .8, tone(FS, .9, .4, .012, -.3)), (.08, .8, tone(D, 1.1, .45, .012, .3)), (.16, .7, tone(D / 2, 1.0, .5, .02))), .6, .3)),
    # two quick touches, the second one closing: kept
    "captura": (-15, lambda: room(mix(.42, (0, .8, tone(D * 4, .08, .3, .0012, -.2)), (.062, 1, tone(A * 2, .34, .28, .003, .2))), .16, .16)),
}
if __name__ == "__main__":
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "assets/sounds"); out.mkdir(parents=True, exist_ok=True)
    for name, (peak, make) in SET.items():
        save(out / f"{name}.wav", make(), peak)
        print(name, (out / f"{name}.wav").stat().st_size // 1024, "kB")
