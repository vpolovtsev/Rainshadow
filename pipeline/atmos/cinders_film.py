"""Rebuild the fire study with the shared player movie assembler."""
# [FICTIONAL] The cut lengths are for the Rainshadow field replay.
if __package__:
    from .field_reel import main
else:
    from field_reel import main


if __name__=='__main__':
    main('cinders')
