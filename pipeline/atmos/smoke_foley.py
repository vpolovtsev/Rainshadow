"""[FICTIONAL] Original Foley for the two kinds of screen in Rainshadow.

Local, reproducible noise, damped resonances and short room returns.
No recording or third-party samples are required.
"""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, sosfilt


RATE = 48000
BANK = Path(__file__).resolve().parents[2] / 'assets/sound'


def make(armored):
    seed = 776810 + int(armored)
    rng = np.random.default_rng(seed)
    t = np.arange(round((1.08 if armored else .794) * RATE)) / RATE

    def noise(low, high):
        filt = butter(3, [low, high], btype="bandpass", fs=RATE, output="sos")
        y = sosfilt(filt, rng.normal(size=t.size))
        return y / np.std(y)

    def tick(at, rise, tail):
        x = np.maximum(t-at, 0)
        return (1 - np.exp(-x/rise))*np.exp(-x/tail)

    def tap(at, frequency, decay):
        return np.sin(2*np.pi*(t-at)*frequency)*tick(at, .00015, decay)

    y = np.zeros_like(t)
    if armored:
        for at, gain in [(0, 1.), (.061, .72), (.107, .52)]:
            y += gain * (.51*noise(77, 289)*tick(at, .0015, .074)
                         + .24*noise(540, 6132)*tick(at, .00066, .0153)
                         + .073*noise(170, 729)*tick(at+.077, .007, .155)
                         + tap(at, 96, .052)*.38)
        name = "cast"
    else:
        for at, gain in [(0, .96), (.084, .33), (.219, .182)]:
            y += gain * (.41*noise(112, 381)*tick(at, .00089, .018)
                         + .119*noise(705, 5642)*tick(at, .00055, .017)
                         + tap(at, 1536, .013)*.22 + tap(at, 762, .023)*.175)
        name = "tumble"
    for _ in range(12):
        offset = rng.integers(658, 9342)
        y[offset:] += y[:-offset]*rng.uniform(-.073, .085)
    return name, y


def vent():
    rng = np.random.default_rng(721884)
    t = np.arange(7*RATE) / RATE

    def band(lo, hi):
        sos = butter(3, [lo, hi], btype="bandpass", fs=RATE, output="sos")
        y = sosfilt(sos, rng.normal(size=t.size))
        return y / np.std(y)

    folds = np.clip(.84 + .151*band(1., 7.) + .035*band(9., 33.), .3, 1.36)
    w = np.maximum(t-.045, 0)
    level = (1-np.exp(-w/.029)) * np.exp(-w*.235) * np.minimum(1., (7-t)/2.)
    y = band(172, 669)*.144 + band(1801, 4327)*.3 + band(731, 6933)*.62
    bright = .436*band(2703, 9833) * np.exp(-w/.97)
    return "fizz", (y*folds + bright)*level


def save(name, signal):
    signal *= np.minimum(1., np.arange(signal.size)[::-1]/(RATE*.053))
    signal = np.tanh(signal*.776)
    raw = np.rint(signal * (25200/np.max(abs(signal)))).astype("<i2")
    with wave.open(str(BANK / f"smoke_{name}.wav"), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        out.writeframes(raw.tobytes())
    print(name, len(raw), "samples")


if __name__ == "__main__":
    for part in (make(True), make(False), vent()):
        save(*part)
