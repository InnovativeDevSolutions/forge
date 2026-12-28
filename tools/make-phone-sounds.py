"""Writes the phone's call sounds to arma/client/addons/phone/sounds.

Everything is synthesized here, so the sounds are ours to ship. Run it again
after changing a tone: python tools/make-phone-sounds.py
"""

import math
import struct
import wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "arma/client/addons/phone/sounds"


def render(length, notes, name):
    """notes: (start, duration, frequencies, volume, decay per second)."""
    samples = [0.0] * int(length * RATE)
    for start, duration, frequencies, volume, decay in notes:
        first = int(start * RATE)
        count = int(duration * RATE)
        for i in range(count):
            if first + i >= len(samples):
                break
            t = i / RATE
            # Short fades, so a note starts and stops without a click.
            fade = min(1.0, t / 0.008, (duration - t) / 0.02)
            tone = sum(math.sin(2 * math.pi * f * t) for f in frequencies)
            samples[first + i] += (
                volume * fade * math.exp(-decay * t) * tone / len(frequencies)
            )
    data = b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples
    )
    with wave.open(str(OUT / name), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)
    print(f"{name}: {length}s, {len(data) // 1024} KB")


OUT.mkdir(parents=True, exist_ok=True)

# Two rising runs of soft bells, then a pause. Repeats every 3 seconds.
melody = [659.26, 783.99, 987.77, 880.0]
render(
    2.0,
    [
        (run * 0.95 + i * 0.16, 0.5, [f, f * 2], 0.42, 6)
        for run in range(2)
        for i, f in enumerate(melody)
    ],
    "ring.wav",
)
# What the caller hears. Repeats every 4 seconds.
render(1.4, [(0, 1.4, [425, 430], 0.22, 0)], "ringback.wav")
render(0.3, [(0, 0.12, [660], 0.3, 4), (0.12, 0.18, [880], 0.3, 6)], "connected.wav")
render(
    0.6, [(0, 0.15, [480], 0.28, 0), (0.22, 0.3, [360], 0.28, 4)], "ended.wav"
)
