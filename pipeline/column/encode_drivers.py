"""[FICTIONAL] Downsample the five unretimed studio takes into a 24 fps offline review."""
import subprocess
import os
import shutil
from pathlib import Path

work = Path('.work')
stage = work / 'cards'
stills = stage / 'drivers'
frames = [stills / f'drivecab{i:03d}.png' for i in range(480)]
if not all(f.is_file() and f.stat().st_size > 5000 for f in frames):
    raise ValueError('missing drivers frames')
bundled = list((work / 'video19/imageio_ffmpeg/binaries').glob('ffmpeg*.exe'))
ffmpeg = os.environ.get('FFMPEG') or (str(bundled[0]) if bundled else shutil.which('ffmpeg'))
if not ffmpeg:
    raise ValueError('Set FFMPEG to a local executable')
subprocess.run([
    ffmpeg, '-v', 'error', '-y', '-framerate', '24', '-i', str(stills / 'drivecab%03d.png'),
    '-frames:v', '480', '-vf', 'scale=1024:640:flags=lanczos,format=yuv420p', '-c:v', 'libx264',
    '-crf', '15', '-preset', 'slow', '-threads', '8', '-movflags', 'faststart',
    str(stage / 'Drivers-study.mp4')
], creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0), check=True)
print('Created Drivers-study.mp4')
