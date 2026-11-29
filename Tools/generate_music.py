#!/usr/bin/env python3
"""Generate original, mood-based instrumental loops using only the Python standard library."""

import math
import random
import sys
import wave
from array import array
from pathlib import Path


SAMPLE_RATE = 22_050
BEATS_PER_MINUTE = 120
BEAT = 60 / BEATS_PER_MINUTE
BAR = BEAT * 4
DURATION = BAR * 4
OUTPUT = Path(__file__).resolve().parents[1] / "Resources" / "Music"

TRACKS = [
    {
        "file": "happy_sunny.wav",
        "root": 60,
        "chords": [(60, 4), (67, 4), (57, 3), (65, 4)],
        "melody": [0, 2, 4, 2, 5, 4, 2, 4, 6, 5, 4, 2, 4, 2, 1, 0],
        "drums": 0.25,
        "seed": 11,
    },
    {
        "file": "happy_walk.wav",
        "root": 62,
        "chords": [(62, 4), (69, 4), (59, 3), (67, 4)],
        "melody": [4, 2, 1, 2, 4, 5, 4, 2, 0, 2, 4, 5, 6, 5, 4, 2],
        "drums": 0.22,
        "seed": 17,
    },
    {
        "file": "calm_rain.wav",
        "root": 62,
        "chords": [(62, 4), (57, 3), (59, 3), (67, 4)],
        "melody": [4, 2, 1, 2, 4, 2, 1, 0, 2, 4, 5, 4, 2, 1, 0, 2],
        "drums": 0.08,
        "seed": 23,
    },
    {
        "file": "calm_forest.wav",
        "root": 67,
        "chords": [(67, 4), (62, 4), (64, 3), (60, 4)],
        "melody": [0, 2, 4, 5, 4, 2, 0, 2, 4, 6, 5, 4, 2, 4, 2, 0],
        "drums": 0.06,
        "seed": 29,
    },
    {
        "file": "sad_moon.wav",
        "root": 57,
        "chords": [(57, 3), (53, 4), (60, 4), (55, 4)],
        "melody": [5, 4, 2, 1, 0, 2, 4, 2, 5, 4, 2, 0, 2, 1, 0, 1],
        "minor": True,
        "drums": 0.05,
        "seed": 31,
    },
    {
        "file": "sad_pier.wav",
        "root": 57,
        "chords": [(57, 3), (55, 4), (53, 4), (60, 4)],
        "melody": [0, 2, 3, 5, 4, 2, 0, 2, 3, 4, 5, 4, 2, 1, 0, 2],
        "minor": True,
        "drums": 0.04,
        "seed": 37,
    },
    {
        "file": "angry_storm.wav",
        "root": 50,
        "chords": [(50, 3), (58, 4), (53, 4), (60, 4)],
        "melody": [0, 0, 3, 2, 5, 4, 3, 2, 0, 2, 5, 3, 6, 5, 3, 0],
        "minor": True,
        "drums": 0.34,
        "seed": 41,
    },
    {
        "file": "excited_pulse.wav",
        "root": 64,
        "chords": [(64, 4), (71, 4), (61, 3), (69, 4)],
        "melody": [0, 2, 4, 6, 5, 4, 2, 4, 6, 5, 4, 2, 4, 6, 5, 4],
        "drums": 0.35,
        "seed": 43,
    },
    {
        "file": "neutral_city.wav",
        "root": 67,
        "chords": [(67, 4), (62, 4), (64, 3), (60, 4)],
        "melody": [0, 2, 4, 2, 5, 4, 2, 4, 6, 4, 2, 0, 2, 4, 2, 0],
        "drums": 0.16,
        "seed": 47,
    },
    {
        "file": "anxious_clock.wav",
        "root": 52,
        "chords": [(52, 3), (60, 4), (55, 4), (62, 4)],
        "melody": [0, 3, 2, 5, 4, 2, 3, 6, 5, 3, 2, 4, 3, 5, 2, 0],
        "minor": True,
        "drums": 0.12,
        "seed": 53,
    },
]


def midi_frequency(note):
    return 440.0 * 2 ** ((note - 69) / 12)


def add_note(left, right, start, duration, note, volume, instrument, pan):
    first = max(0, int(start * SAMPLE_RATE))
    count = min(int(duration * SAMPLE_RATE), len(left) - first)
    if count <= 0:
        return

    frequency = midi_frequency(note)
    left_gain = math.cos((pan + 1) * math.pi / 4)
    right_gain = math.sin((pan + 1) * math.pi / 4)
    attack = 0.12 if instrument == "pad" else 0.012
    release = 0.12 if instrument == "pad" else 0.055

    for offset in range(count):
        time = offset / SAMPLE_RATE
        remaining = duration - time
        if instrument == "pad":
            envelope = min(1.0, time / attack, remaining / release)
            fundamental = math.sin(2 * math.pi * frequency * time)
            detuned = math.sin(2 * math.pi * frequency * 1.003 * time)
            sample = 0.45 * fundamental + 0.35 * detuned
            sample += 0.12 * math.sin(4 * math.pi * frequency * time)
        elif instrument == "bass":
            envelope = min(1.0, time / 0.008, remaining / release)
            sample = math.sin(2 * math.pi * frequency * time)
            sample += 0.24 * math.sin(6 * math.pi * frequency * time)
            sample += 0.08 * math.sin(10 * math.pi * frequency * time)
        else:
            envelope = min(1.0, time / attack, remaining / release)
            envelope *= math.exp(-2.2 * time / max(duration, 0.1))
            sample = 0.72 * math.sin(2 * math.pi * frequency * time)
            sample += 0.20 * math.sin(4 * math.pi * frequency * time)
            sample += 0.08 * math.sin(6 * math.pi * frequency * time)

        value = sample * envelope * volume
        index = first + offset
        left[index] += value * left_gain
        right[index] += value * right_gain


def add_drum(left, right, start, kind, volume, rng, pan=0.0):
    first = int(start * SAMPLE_RATE)
    duration = 0.22 if kind == "kick" else 0.16 if kind == "snare" else 0.045
    count = min(int(duration * SAMPLE_RATE), len(left) - first)
    left_gain = math.cos((pan + 1) * math.pi / 4)
    right_gain = math.sin((pan + 1) * math.pi / 4)

    for offset in range(count):
        time = offset / SAMPLE_RATE
        if kind == "kick":
            envelope = math.exp(-19 * time)
            frequency = 92 - 48 * min(1.0, time / duration)
            sample = math.sin(2 * math.pi * frequency * time) * envelope
        elif kind == "snare":
            envelope = math.exp(-25 * time)
            body = math.sin(2 * math.pi * 185 * time) * 0.25
            sample = (rng.uniform(-1, 1) * 0.75 + body) * envelope
        else:
            envelope = math.exp(-85 * time)
            sample = rng.uniform(-1, 1) * envelope

        index = first + offset
        value = sample * volume
        left[index] += value * left_gain
        right[index] += value * right_gain


def compose(track):
    sample_count = int(DURATION * SAMPLE_RATE)
    left = array("d", [0.0]) * sample_count
    right = array("d", [0.0]) * sample_count
    rng = random.Random(track["seed"])
    chords = track["chords"]

    for bar_index, (root, quality) in enumerate(chords):
        bar_start = bar_index * BAR
        triad = [root, root + quality, root + 7]

        for voice, note in enumerate(triad):
            add_note(
                left, right, bar_start, BAR - 0.05, note,
                0.075, "pad", (-0.25, 0.0, 0.25)[voice]
            )

        arp = [note + 12 for note in triad] + [triad[1] + 12]
        for step in range(8):
            note = arp[(step + bar_index) % len(arp)]
            add_note(
                left, right, bar_start + step * BEAT / 2, 0.31,
                note, 0.105, "pluck", -0.3 if step % 2 == 0 else 0.3
            )

        for beat_index in (0, 2):
            add_note(
                left, right, bar_start + beat_index * BEAT, 0.42,
                root - 24, 0.20, "bass", 0.0
            )

        for beat_index in range(4):
            time = bar_start + beat_index * BEAT
            if track["drums"] > 0.07 and beat_index in (0, 2):
                add_drum(left, right, time, "kick", track["drums"], rng)
            if track["drums"] > 0.18 and beat_index in (1, 3):
                add_drum(left, right, time, "snare", track["drums"] * 0.45, rng)

        for eighth in range(8):
            add_drum(
                left, right, bar_start + eighth * BEAT / 2,
                "hat", track["drums"] * 0.16 + 0.006, rng,
                -0.55 if eighth % 2 == 0 else 0.55
            )

    intervals = (
        (0, 2, 3, 5, 7, 8, 10, 12)
        if track.get("minor")
        else (0, 2, 4, 5, 7, 9, 11, 12)
    )
    scale = [track["root"] + step for step in intervals]
    motif = track["melody"]
    for step, degree in enumerate(motif):
        bar_index = step // 4
        beat_index = step % 4
        chord_root = chords[bar_index][0]
        note = scale[degree]
        if note < chord_root + 5:
            note += 12
        add_note(
            left, right, step * BEAT, 0.38, note,
            0.18, "pluck", 0.28 if bar_index % 2 else -0.28
        )

    delay = int(0.19 * SAMPLE_RATE)
    for index in range(delay, sample_count):
        left[index] += left[index - delay] * 0.10
        right[index] += right[index - delay] * 0.10

    fade_samples = int(0.08 * SAMPLE_RATE)
    peak = max(max(map(abs, left)), max(map(abs, right)))
    gain = 0.82 / max(peak, 1e-9)
    pcm = array("h")
    for index in range(sample_count):
        fade = min(1.0, (sample_count - index) / fade_samples)
        pcm.append(int(max(-1.0, min(1.0, left[index] * gain * fade)) * 32767))
        pcm.append(int(max(-1.0, min(1.0, right[index] * gain * fade)) * 32767))
    if sys.byteorder != "little":
        pcm.byteswap()
    return pcm


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    for track in TRACKS:
        path = OUTPUT / track["file"]
        with wave.open(str(path), "wb") as audio:
            audio.setnchannels(2)
            audio.setsampwidth(2)
            audio.setframerate(SAMPLE_RATE)
            audio.writeframes(compose(track).tobytes())
        print(f"Wrote {path}")


if __name__ == "__main__":
    main()
