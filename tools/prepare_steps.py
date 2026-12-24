"""Build the optional mono footstep bank from local CC0 recordings.

Run with Python, NumPy and FFmpeg. Source links and recording credits are
in CREDITS.md. The bedroom only needs the finished WAV.
"""
import argparse
from pathlib import Path
import subprocess
import wave

import numpy as np
from numpy.typing import NDArray

RATE = 24000
LENGTH = 8640
SLIPPERS = (1.52, 2.99, 4.32, 7.24, 8.60, 11.34, 14.92, .12)
SHOES = (4.89, 5.77, 11.62, 16.0, 20.61, 21.52, 24.46, 2.05)
Signal = NDArray[np.float64]


def decode(file: Path) -> Signal:
    data = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(file), "-ac", "1",
        "-ar", str(RATE), "-f", "f32le", "-"
    ])
    return np.frombuffer(data, dtype="<f4").astype(np.float64)


def trim(raw: Signal, peak: float) -> Signal:
    start = round((peak - .036) * RATE)
    x = raw[start:start + LENGTH].copy()
    # Preserve the sole flex and the room decay. Compress the very short
    # leading peak separately so a heel never sounds like a sharp knock.
    rms = np.sqrt(np.convolve(x * x, np.ones(460) / 460, mode="same"))
    x /= np.maximum(rms, rms.max() * .10) ** .38
    return x / np.sqrt(np.mean(x * x))


def finish(x: Signal, rug: bool) -> bytes:
    t = np.arange(LENGTH) / RATE
    f = np.fft.rfftfreq(LENGTH, 1 / RATE)
    # Roll off floor resonance and the upper click of the wooden boards.
    low = 220 if rug else 126
    high = 1550 if rug else 2680
    eq = (1 - np.exp(-(f / low) ** 3)) / np.sqrt(1 + (f / high) ** 6)
    x = np.fft.irfft(np.fft.rfft(x) * eq)
    attack = np.minimum(t / (.080 if rug else .058), 1)
    fade = np.clip((.265 - t) / .171, 0, 1)
    x *= np.sin(attack * np.pi / 2) ** 2 * np.sin(fade * np.pi / 2) ** 2
    x = .42 * np.tanh(.067 * x / np.sqrt(np.mean(x * x)))
    return (x * 32767).astype("<i2").tobytes()


def build(slippers: Path, wood: Path, output: Path) -> None:
    a, b = decode(slippers), decode(wood)
    with wave.open(str(output), "wb") as bank:
        bank.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        for rug in (False, True):
            for s, w in zip(SLIPPERS, SHOES, strict=True):
                shoe = trim(b, w)
                pad = trim(a, s)
                # Carpet favours the brush of fabric over the hard sole.
                t = np.arange(LENGTH) / RATE
                # A restrained wood layer only under the landing, without
                # the second tap of the heavier shoe.
                board = shoe * np.exp(-((t - .042) / .034) ** 2)
                bank.writeframes(finish(pad + board * (.09 if rug else .46), rug))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("slippers", type=Path)
    parser.add_argument("wood", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.slippers, args.wood, args.output)
