"""[FICTIONAL] Original game replay. No retouching or scale changes."""
from argparse import ArgumentParser
from pathlib import Path
from road_proofs import ROOT, export_frames


STILLS = (
    "unseen", "first", "kit", "second", "again", "regraded",
    "door-before", "door-fall", "door-after", "porch",
)


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("capture", type=Path)
    args = parser.parse_args()
    dest = ROOT / "design/atlas/discovery"
    sizes = export_frames(args.capture, dest, [(name, name) for name in STILLS])
    print(len(sizes), "native frames", sum(sizes), "bytes")
