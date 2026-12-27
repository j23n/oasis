#!/usr/bin/env python3
"""Makes the app's sounds: a bell, a stream and rain. Usage: Tools/sounds.py App/Oasis/Sounds

They are computed, not recorded, so they carry no license. Needs numpy.
"""
import pathlib
import sys
import wave

import numpy as np

RATE = 32_000
rng = np.random.default_rng(23)


def write(path, sound, peak):
    sound = sound / np.max(np.abs(sound)) * peak
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


def band(length, low, high, slope=1.0):
    """Noise between two frequencies, quieter toward the high end. It loops without a seam."""
    spectrum = np.fft.rfft(rng.standard_normal(length))
    f = np.fft.rfftfreq(length, 1 / RATE)
    shape = 1 / np.maximum(f, 20) ** slope
    shape *= 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
    sound = np.fft.irfft(spectrum * shape, length)
    return sound / np.std(sound)


def drift(length, seconds, depth):
    """A slow swell around 1 that also loops."""
    cycles = max(1, int(length / RATE / seconds))
    t = np.arange(length) / length
    swell = sum(np.sin(2 * np.pi * (cycles + k) * t + rng.uniform(0, 6.28)) / (k + 1) for k in range(4))
    return 1 + depth * swell / np.max(np.abs(swell))


def drops(length, count, low, high, decay, bend):
    """Short falling or rising tones at random moments, wrapped around the loop's end."""
    sound = np.zeros(length)
    n = int(RATE * decay * 6)
    t = np.arange(n) / RATE
    for _ in range(count):
        f, start = rng.uniform(low, high), rng.integers(length)
        tone = np.sin(2 * np.pi * (f * t + bend * f * t**2)) * np.exp(-t / decay) * (1 - np.exp(-t * 900))
        sound[(start + np.arange(n)) % length] += tone * rng.uniform(0.2, 1) ** 2
    return sound


def bell():
    t = np.arange(RATE * 7) / RATE
    partials = [(1, 1, 3.2), (2.005, 0.55, 2.2), (2.76, 0.35, 1.5), (4.07, 0.16, 0.9), (5.4, 0.1, 0.5)]
    sound = sum(a * np.sin(2 * np.pi * 330 * r * t) * np.exp(-t / d) for r, a, d in partials)
    sound *= 1 + 0.06 * np.sin(2 * np.pi * 1.3 * t)
    return sound * (1 - np.exp(-t * 180)) * np.clip((7 - t) / 1.5, 0, 1)


def stream(length):
    water = band(length, 250, 1400, 0.7) * drift(length, 6, 0.3) + 0.5 * band(length, 900, 4200, 0.6) * drift(length, 3, 0.4)
    return water + 1.6 * drops(length, 1300, 380, 1300, 0.018, 4.5)


def rain(length):
    return band(length, 500, 9000, 0.35) * drift(length, 9, 0.18) + 0.5 * band(length, 90, 420, 0.8) + 1.1 * drops(length, 2600, 1500, 5200, 0.003, 0)


def main():
    target = pathlib.Path(sys.argv[1])
    target.mkdir(parents=True, exist_ok=True)
    write(target / "bell.wav", bell(), 0.6)
    write(target / "stream.wav", stream(RATE * 30), 0.55)
    write(target / "rain.wav", rain(RATE * 30), 0.5)


if __name__ == "__main__":
    main()
