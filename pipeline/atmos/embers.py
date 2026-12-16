"""Bake the two original fire beds using the credited CC0 recording.
python -B pipeline/atmos/embers.py
"""
# [FICTIONAL] A distant, low roll and a close, much drier crackle.
from argparse import ArgumentParser
from pathlib import Path
import hashlib
import subprocess
import wave

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[2]
RECORDING = ROOT / 'reference/cinders/fire.wav'
RATE = 32000


def filter_band(samples, low, high, order=3):
    sos = signal.butter(order, [low, high], fs=RATE, btype='bandpass', output='sos')
    return signal.sosfilt(sos, samples)


def normalize(x):
    return (x - x.mean()) / max(1.e-9, x.std())


def seamless(signal, seconds, blend):
    # Equal power overlap on the seam. Away from this short region no
    # time window is repeated anywhere else inside the take.
    n, b = round(seconds * RATE), round(blend * RATE)
    theta = np.arange(b) * np.pi / (2 * b)
    out = signal[:n].copy()
    out[:b] = signal[n:n+b] * np.cos(theta) + out[:b] * np.sin(theta)
    return out - out.mean()


def bake():
    if hashlib.sha256(RECORDING.read_bytes()).hexdigest() != '1249cb19c1cf693eccbb5e05671f15c7df5c62cbcf04162696d75183e57b0b37':
        raise ValueError('The raw ambience differs from the credited recording')
    with wave.open(str(RECORDING)) as f:
        if (f.getsampwidth(), f.getnchannels(), f.getframerate()) != (2, 2, 44100):
            raise ValueError('Unexpected recording format')
        pair = np.frombuffer(f.readframes(f.getnframes()), dtype='<i2').reshape(-1, 2)
        field = signal.resample_poly(pair.mean(axis=1)/32768., 320, 441)
    direct = normalize(filter_band(field, 194, 13350))
    flecks = normalize(filter_band(field, 1530, 11123))
    # Keep the actual space between the strongest cracks. Soften only the
    # hottest transient peaks, so the smaller steps still carry on a laptop.
    close = .78*direct + .54*flecks
    close = np.tanh(close*.106)
    sparks = seamless(close[round(RATE*1.74):], 17.86, 1.28)
    # The low note breathes over longer spans than the surface crackle.
    # Delay the recorded rumbles and colour two independent noise bands.
    rng = np.random.default_rng(14763)
    bed = normalize(filter_band(field, 81, 410))
    wind = normalize(filter_band(rng.standard_normal(len(field)), 59, 188))
    purr = normalize(filter_band(rng.standard_normal(len(field)), 103, 583))
    gust = normalize(filter_band(rng.standard_normal(len(field)), .39, 1.92, 2))
    rise = normalize(filter_band(rng.standard_normal(len(field)), 1.71, 6.3, 2))
    tone = .68*wind*(1.+.18*gust) + .41*purr*(1.+.145*rise) + .54*np.tanh(bed*.63)
    roll = seamless(tone[round(RATE*7.125):], 12.91, 1.979)
    return {'crackle':sparks, 'hearth':roll}


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--out', type=Path, default=ROOT / 'assets/sound')
    parser.add_argument('--encoder', type=Path, help='FFmpeg binary')
    args = parser.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    if args.encoder:
        encoder = str(args.encoder)
    else:
        import imageio_ffmpeg
        encoder = imageio_ffmpeg.get_ffmpeg_exe()
    for key, samples in bake().items():
        samples *= min(.115/samples.std(), .79/abs(samples).max())
        file = args.out / (key+'.ogg')
        ff = [encoder, '-v', 'error', '-cpucount', '2', '-nostdin', '-threads', '1']
        subprocess.run(ff+['-f', 'f32le', '-ac', '1', '-ar', str(RATE), '-i', '-',
            '-c:a', 'libvorbis', '-q:a', '6', '-fflags', '+bitexact', '-flags:a', '+bitexact',
            '-y', str(file)], input=samples.astype('<f4').tobytes(), check=True)
        raw = subprocess.check_output(ff+['-i', str(file), '-f', 'f32le', '-'])
        data = np.frombuffer(raw, '<f4')
        err = abs(len(data)-len(samples))
        seam = abs(data[0]-data[-1])
        # Match the seam to an ordinary step in the recording, including
        # any change caused by the lossy transform.
        cap = max(.025, float(np.quantile(abs(np.diff(data)),.986)))
        if err>512 or seam>cap or not np.isfinite(data).all() or abs(data).max()>.997:
            raise ValueError((key, err, seam, cap, abs(data).max()))
        print(f'{key} {len(data)/RATE:.3f}s / {20*np.log10(data.std()):.1f} dB rms / '
              f'peak {abs(data).max():.4f} / seam {seam:.5f} limit {cap:.5f}')


if __name__ == '__main__':
    main()
