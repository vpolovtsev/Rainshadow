"""Offline field recording edit for the tracked vehicle studies.

Sources and attribution live in reference/fleet/SOURCES.txt. Run with
the same libraries as mix.py. All outputs are mono positional sounds.
"""
# [FICTIONAL] Timing, layering and the relative levels belong to this mix.
from mix import ROOT, RATE, read, export, fade, band, norm, np

VIDEO = ROOT / "reference/fleet/video"


def reports():
    # Two different attacks from the moving camera. Preserve the reflection
    # and low rumble of the second recording. Gate wind ahead of each peak.
    far = read(VIDEO / "921072.mp4", 1.727, 1.93)
    for i, at in enumerate((3.286, 7.588)):
        close = read(VIDEO / "883259.mp4", at, 1.89 - .19 * i)
        t = np.arange(len(close)) / RATE
        lead = norm(band(fade(close, .012, .22), 49, 12850))
        roll = norm(band(fade(far, .012, .28), 35, 288 if i else 580))
        offset = round((.018 if i else .008) * RATE)
        decay = np.exp(-t * (1.03 if i else .76))
        near = lead * (.71 + .37 * np.exp(-t * 19))
        near[offset:] += roll[:len(close) - offset] * (.75 if i else .83)
        # Round the hardest acoustic peaks before game's distance falloff.
        export(f"report{i}", fade(np.tanh(.216 * near * decay), .005, .37))


def guns():
    # Keep the two different onsets from Fort Cavazos. A gust across
    # the camera spoils the second tail, so borrow the open field decay
    # of the first take once the initial reflections have passed.
    source = read(VIDEO / "944609.mp4")
    length = round(1.498 * RATE)
    t = np.arange(length) / RATE
    take = [source[round(x * RATE):round(x * RATE) + length] for x in (25.138, 13.816)]
    reflection = np.roll(take[0], round(.049 * RATE))
    for i, wave in enumerate(take):
        if i:
            weight = np.clip((t - .146) / .187, 0., 1.)
            wave = wave * (1. - weight) + reflection * weight * .91
        air = norm(band(fade(wave, .011, .22), 153, 12450))
        body = norm(band(fade(wave, .012, .35), 47, 177))
        decay = np.exp(-t * (.92 + i * .074))
        close = air * (.72 + .41 * np.exp(-t * 16.)) + body * (.88 if i else .74)
        export(f"gun{i}", fade(np.tanh(.17 * decay * close), .009, .423))


if __name__ == "__main__":
    reports()
    guns()
