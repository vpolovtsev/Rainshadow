"""Rebuild the six positional rollover sounds with the field mix tools.
The five CC0 source recordings and their IDs are in reference/rollover.
"""
# [FICTIONAL] Edits and playback speed are for the Rainshadow game mix.
from functools import lru_cache

from mix import ROOT, RATE, read, export, fade, band, pitch, norm, add, np

SOURCE = ROOT / "reference/rollover"


@lru_cache(None)
def take(number):
    return read(SOURCE / f"{number}.mp3")


def cut(number, a, seconds, speed, lo=70, hi=11200):
    x = take(number)[round(a*RATE):round((a+seconds)*RATE)]
    return norm(fade(band(pitch(x, speed), lo, hi), .005, .097))


def mix():
    # The three metal impacts use different parts of Craig Smith's
    # recording. A low filtered door impact adds mass underneath the tin.
    for i, (on, rate, tail, drop) in enumerate([
            (.107, .74, 7.695, .0), (3.301, .84, 12.42, .084), (6.691, .79, 8.839, .043)]):
        out = np.zeros(round(RATE * [.887, 1.214, 1.041][i]))
        add(out, cut(675475, on, .74, rate, 81, 8950))
        add(out, cut(723974, .069, .63, .68+.083*i, 36, 269), drop, .81)
        add(out, cut(675475, tail, .443, .827, 141, 9780), .34+.084*i, .411)
        export(f"buckle{i}", np.tanh(out*.231))

    # Separate splinter, weight, foliage and debris. Each release has
    # one sharp leading crack followed by a lower wooden knock.
    for i, (snap, knock, leaves) in enumerate([
            (.171, 10.862, 23.71), (4.921, 29.967, 24.31), (7.518, 41.512, 25.04)]):
        out = np.zeros(round(RATE * [.916, 1.118, .983][i]))
        add(out, cut(369986, snap, .48, .73+.048*i, 66), .0, .79)
        add(out, cut(452093, knock, .82, .79, 49, 3601), .013, .877)
        add(out, cut(150203, leaves, .742, .924, 123), .093, .419)
        export(f"fibre{i}", np.tanh(out*.176))


if __name__ == "__main__":
    mix()
