"""Offline field recording edit for the tracked vehicle studies.

Sources and attribution live in reference/fleet/SOURCES.txt. Run with
the same libraries as mix.py. Both outputs are mono positional sounds.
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


if __name__ == "__main__":
    reports()
