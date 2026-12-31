#!/usr/bin/env python3
# /// script
# requires-python = ">=3.10"
# dependencies = ["numpy>=2", "soundfile>=0.12"]
# ///
"""Makes all of Lekstugan's sounds and music from code.

    uv run tools/make_sounds.py

Writes to core/audio/: effects as WAV, loops and tunes as Ogg. Open tools/sounds.html to listen to everything.
Tunes are written as rows of notes, and the loops are seamless.

Every sound has its own randomness, seeded from its name: changing one leaves the others the same.
"""
import hashlib
import json
import re
import zlib
from pathlib import Path

import numpy as np
import soundfile

SR = 44100
ROOT = Path(__file__).parent.parent
OUT = ROOT / "core" / "audio"
HASHES = Path(__file__).parent / "sound_hashes.json"
STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hertz(note):
    name, sharp, octave = re.match(r"([A-G])([b#]?)(\d)$", note).groups()
    midi = 12 * (int(octave) + 1) + STEPS[name] + {"": 0, "#": 1, "b": -1}[sharp]
    return 440 * 2 ** ((midi - 69) / 12)


def time(seconds):
    return np.arange(int(seconds * SR)) / SR


def mix(*layers):
    """Plays (start in seconds, sound) together."""
    out = np.zeros(max(int(at * SR) + len(x) for at, x in layers))
    for at, x in layers:
        start = int(at * SR)
        out[start:start + len(x)] += x
    return out


# --- raw material ---

def noise(rng, seconds, low, high):
    """Noise between two frequencies. It's circular, so it can be looped."""
    n = int(seconds * SR)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spectrum *= 1 / (1 + (low / np.maximum(f, 1)) ** 6) / (1 + (f / high) ** 6)
    x = np.fft.irfft(spectrum, n)
    return x / np.abs(x).max()


def hit(seconds, decay, attack=.001):
    """The shape of something struck: loud at once, then fading."""
    t = time(seconds)
    return np.minimum(t / attack, 1) * np.exp(-t / decay) * np.minimum((seconds - t) / .004, 1).clip(0)


def slide(start, end, seconds, decay):
    """A tone gliding from one pitch to another: drops, pops and thuds."""
    t = time(seconds)
    f = start * (end / start) ** (t / seconds)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * hit(seconds, decay)


def grains(rng, seconds, count, low, high, decay=.008):
    """Many little cracks, thinning out: crunching and crumpling."""
    layers = [(0, np.zeros(int(seconds * SR)))]
    for at in np.sort(rng.random(count) ** 1.5) * (seconds - .04):
        layers.append((at, noise(rng, .035, low, high) * hit(.035, decay) * rng.uniform(.3, 1)))
    return mix(*layers)


# --- instruments ---

def partials(hz, seconds, parts, attack=.002):
    t = time(seconds)
    x = sum(gain * np.sin(2 * np.pi * hz * ratio * t) * np.exp(-t / decay)
            for ratio, gain, decay in parts if hz * ratio < SR / 2.2)
    return x * np.minimum(t / attack, 1) * np.minimum((seconds - t) / .02, 1).clip(0)


def marimba(hz, seconds=.5):
    return partials(hz, max(seconds, .5), [(1, 1, .22), (3.93, .22, .06), (9.2, .06, .025)])


def music_box(hz, seconds=1.2):
    return partials(hz, max(seconds, 1.4), [(1, 1, .5), (2, .22, .3), (3.01, .16, .18), (5.4, .05, .07)])


def pluck(hz, seconds=.8):
    return partials(hz, max(seconds, .9), [(n, 1 / n ** 1.5, .42 / n ** .7) for n in range(1, 8)], .003)


def bass(hz, seconds):
    # A phone's speaker can't play the lowest tone: the ones above it carry the bass line.
    return partials(hz, seconds + .15, [(1, .8, .5), (2, .6, .35), (3, .28, .22), (4, .1, .15)], .008)


def flute(hz, seconds):
    t = time(seconds + .12)
    wobble = np.minimum(t / .35, 1) * .0035 * np.sin(2 * np.pi * 4.8 * t)
    phase = 2 * np.pi * hz * np.cumsum(1 + wobble) / SR
    x = np.sin(phase) + .2 * np.sin(2 * phase) + .07 * np.sin(3 * phase)
    return x * np.minimum(t / .05, 1) * np.minimum((t[-1] - t) / .12, 1).clip(0) * .8


def bell(hz, seconds):
    return partials(hz, seconds, [(1, 1, .55), (2.0, .5, .4), (2.76, .35, .25), (5.4, .2, .1)], .001)


def notes(score, instrument, gap=1.0):
    """"C5:.1 E5:.2": notes one after the other, and how long until the next one."""
    layers, at = [], 0
    for token in score.split():
        note, seconds = token.split(":")
        if note != "-":
            layers.append((at, instrument(hertz(note), float(seconds) * gap)))
        at += float(seconds)
    return mix(*layers)


def room(x, seconds=.7, amount=.16, seed=1, loop=False):
    """A little echo from walls."""
    rng = np.random.default_rng(seed)
    n = len(x) if loop else len(x) + int(seconds * SR)
    tail = noise(rng, seconds, 200, 5000) * np.exp(-time(seconds) * 6 / seconds)
    tail /= np.sqrt(np.sum(tail ** 2))
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(tail, n), n)
    dry = np.pad(x, (0, n - len(x)))
    return dry + amount * wet


def horn(hz, seconds):
    t = time(seconds)
    x = sum(np.sin(2 * np.pi * hz * k * n * t) / n ** 1.4 for k in (1, 1.26) for n in range(1, 6))
    return x * np.minimum(t / .012, 1) * np.minimum((seconds - t) / .04, 1).clip(0)


def meow():
    """Mee-ow: the tone rises and falls, and the mouth opens and closes."""
    seconds = .62
    t = time(seconds)
    u = t / seconds
    phase = 2 * np.pi * np.cumsum(560 + 260 * np.sin(np.pi * u ** .7) - 150 * u) / SR
    mouth = np.sin(np.pi * u ** .8)
    x = np.sin(phase) + (.25 + .5 * mouth) * np.sin(2 * phase) + .45 * mouth * np.sin(3 * phase) + .15 * mouth * np.sin(4 * phase)
    return x * np.minimum(t / .06, 1) * np.minimum((seconds - t) / .16, 1).clip(0)


def quack(rng):
    """A buzzing voice through a beak that opens fast (qua) and shuts at once (ck)."""
    seconds = .23
    t = time(seconds)
    u = t / seconds
    hz = 250 + 90 * np.sin(np.pi * np.minimum(u * 1.5, 1)) - 60 * u
    phase = 2 * np.pi * np.cumsum(hz) / SR
    opening = np.minimum(t / .07, 1) ** .7
    x = np.zeros(len(t))
    for n in range(1, 25):
        f = n * hz
        loud = sum(much * np.exp(-((f - at) / wide) ** 2) for at, wide, much in (
            (500 + 550 * opening, 260, 1), (900 + 850 * opening, 330, .8), (2900, 500, .4)))
        x += (loud + .05) * np.sin(n * phase) / n ** .3
    x *= np.minimum(t / .012, 1) * np.minimum((seconds - t) / .025, 1).clip(0) * (1 - .35 * u)
    return mix((0, x / np.abs(x).max()), (seconds + .012, .22 * noise(rng, .035, 1200, 4000) * hit(.035, .008)))


def yawn(rng):
    """Aaah: up, and then slowly down, with a lot of breath in it."""
    seconds = 1.2
    t = time(seconds)
    u = t / seconds
    phase = 2 * np.pi * np.cumsum(300 + 210 * np.sin(np.pi * u ** .6) - 60 * u) / SR
    x = np.sin(phase) + .4 * np.sin(2 * phase) + .15 * np.sin(3 * phase) + .35 * noise(rng, seconds, 500, 2400)
    return x * np.minimum(t / .18, 1) * np.minimum((seconds - t) / .5, 1).clip(0)


def siren():
    """Two soft tones, like a toy. The loop is a whole number of turns."""
    seconds = 1.6
    n = int(seconds * SR)
    u = np.arange(n) / n
    high = 1 / (1 + np.exp(-24 * np.sin(2 * np.pi * u)))
    hz = 440 + (587 - 440) * high
    phase = np.cumsum(hz) / SR
    phase = 2 * np.pi * phase * round(phase[-1]) / phase[-1]
    return np.sin(phase) + .25 * np.sin(2 * phase) + .1 * np.sin(3 * phase)


# --- effects: name -> (what it's for, how loud, how to make it) ---

EFFECTS = {
    # Everywhere
    "tap": ("A button", .30, lambda r: marimba(hertz("C5"), .3)),
    "page": ("Turning a page in the menu", .22, lambda r: noise(r, .26, 700, 3500) * np.sin(np.pi * time(.26) / .26) ** 2),
    "pop": ("Picking something up", .34, lambda r: slide(380, 900, .09, .05)),
    "drop": ("Putting it down", .36, lambda r: mix((0, slide(420, 190, .13, .05)), (0, .2 * noise(r, .05, 300, 2000) * hit(.05, .012)))),
    "done": ("Saved, or a step finished", .34, lambda r: room(mix((0, notes("G5:.09 C6:.09 E6:.3", marimba)), (.18, .4 * music_box(hertz("E6")))))),
    "fanfare": ("The food is eaten up!", .42, lambda r: room(mix(
        (0, notes("C5:.13 E5:.13 G5:.13 C6:.26 A5:.13 C6:.5", marimba)), (.65, .5 * notes("C6:.08 E6:.08 G6:.08 C7:.6", music_box)),
        (.78, .5 * notes("C4:.6", pluck)), (.78, .4 * notes("G4:.6", pluck)), (.78, .4 * notes("E5:.6", pluck))))),
    # Meadow
    "whoosh": ("Blowing wind", .30, lambda r: mix((0, noise(r, .7, 250, 900) * np.sin(np.pi * time(.7) / .7) ** 2),
                                                 (.08, .6 * noise(r, .5, 900, 2600) * np.sin(np.pi * time(.5) / .5) ** 3))),
    "sparkle": ("The meadow is put back, and glitter", .26, lambda r: room(notes("C6:.05 E6:.05 G6:.05 B6:.05 C7:.05 E7:.5", music_box), .9, .25)),
    # Drawing
    "stamp": ("A stamp on the paper", .42, lambda r: mix((0, slide(520, 170, .12, .035)), (0, .5 * noise(r, .06, 400, 2500) * hit(.06, .014)))),
    "undo": ("Undo", .28, lambda r: notes("E5:.08 C5:.2", marimba)),
    "paper": ("A new page", .24, lambda r: noise(r, .34, 1800, 8000) * np.sin(np.pi * time(.34) / .34) * (.55 + .45 * np.sin(2 * np.pi * 17 * time(.34)))),
    "crumple": ("A drawing thrown away", .34, lambda r: grains(r, .55, 38, 1200, 6500)),
    # Puzzle
    "click": ("Two pieces fit together", .44, lambda r: mix((0, partials(620, .14, [(1, 1, .03), (2.6, .5, .015)], .001)), (.035, .7 * partials(930, .16, [(1, 1, .04), (2.4, .3, .015)], .001)), (0, .4 * noise(r, .03, 1500, 6000) * hit(.03, .006)))),
    # City
    "horn": ("Tapping the police car, the fire engine or the ambulance", .30, lambda r: mix((0, horn(392, .13)), (.17, horn(392, .24)))),
    "meow": ("The cat", .34, lambda r: meow()),
    "hiss": ("The fire goes out", .26, lambda r: noise(r, .9, 1500, 7000) * np.minimum(time(.9) / .05, 1) * np.exp(-time(.9) / .28)),
    # Bedtime
    "squeeze": ("Toothpaste on the brush", .30, lambda r: mix((0, noise(r, .32, 500, 2200) * np.sin(np.pi * time(.32) / .32)), (.05, .7 * slide(300, 620, .22, .12)))),
    "cloth": ("Clothes on and off, and the towel", .28, lambda r: mix((0, noise(r, .2, 900, 4500) * np.sin(np.pi * time(.2) / .2) ** 2), (.15, .7 * noise(r, .22, 700, 3500) * np.sin(np.pi * time(.22) / .22) ** 2))),
    "flush": ("The toilet", .34, lambda r: mix((0, noise(r, 2.1, 300, 2600) * np.minimum(time(2.1) / .12, 1) * np.exp(-time(2.1) / .8) * (.8 + .2 * np.sin(2 * np.pi * 7 * time(2.1)))),
                                             (1.0, .5 * drops(r, 1.0, 30, 220, 560) * np.sin(np.pi * time(1.0))))),
    "quack": ("The rubber duck", .34, lambda r: quack(r)),
    "yawn": ("Somebody is sleepy", .30, lambda r: yawn(r)),
    # The shops
    "beep": ("The scanner", .22, lambda r: partials(1320, .13, [(1, 1, .2), (2, .25, .2), (3, .12, .2)], .004) * np.minimum((.13 - time(.13)) / .02, 1).clip(0)),
    "coin": ("A coin", .30, lambda r: mix((0, partials(2350, .3, [(1, 1, .07), (1.52, .7, .05), (2.63, .5, .03)], .001)), (.06, .5 * partials(2600, .25, [(1, 1, .05), (1.52, .6, .04)], .001)))),
    "register": ("The till, when the customer has paid", .38, lambda r: mix((0, .6 * slide(300, 180, .08, .03)), (.03, .5 * noise(r, .09, 1500, 6000) * hit(.09, .02)), (.12, bell(hertz("E6"), .9)), (.2, .8 * bell(hertz("B6"), .9)))),
    # Kitchen
    "egg_tap": ("Tapping the egg", .38, lambda r: mix((0, .8 * noise(r, .04, 1500, 6000) * hit(.04, .006)), (0, slide(1250, 900, .05, .014)))),
    "egg_crack": ("The egg breaks", .46, lambda r: mix((0, grains(r, .22, 16, 1500, 7000)), (0, .7 * slide(1100, 700, .05, .015)))),
    "plop": ("Something lands in the bowl", .40, lambda r: mix((0, slide(260, 780, .13, .05)), (.05, .35 * slide(420, 1100, .1, .035)), (0, .25 * noise(r, .12, 300, 1800) * hit(.12, .03)))),
    "rattle": ("Vegetables or pasta falling in", .34, lambda r: mix(*[(.045 * i + r.uniform(0, .025), slide(r.uniform(500, 900), r.uniform(300, 480), .07, .016) * r.uniform(.4, 1)) for i in range(13)])),
    "chop": ("The knife on the cutting board", .46, lambda r: mix((0, .9 * noise(r, .08, 1800, 7000) * hit(.08, .014)), (.015, partials(430, .16, [(1, 1, .035), (2.4, .5, .02)], .001)))),
    "tick": ("The dial passes a number", .22, lambda r: mix((0, slide(2300, 1900, .02, .005)), (0, .4 * slide(900, 800, .03, .008)))),
    "right": ("The dial is right", .34, lambda r: room(notes("E5:.08 B5:.3", marimba))),
    "oven_tick": ("The timer, every second", .15, lambda r: slide(1500, 1300, .03, .008)),
    "door": ("The oven door", .40, lambda r: mix((0, slide(330, 150, .16, .045)), (0, .4 * noise(r, .08, 500, 3000) * hit(.08, .015)), (.09, .4 * slide(900, 700, .05, .012)))),
    "pling": ("The food is ready", .44, lambda r: mix((0, bell(hertz("A5"), 1.6)), (.17, bell(hertz("A5"), 1.6)))),
    "cut": ("Cutting out a cookie", .36, lambda r: mix((0, slide(300, 640, .08, .03)), (.03, .4 * noise(r, .05, 800, 3500) * hit(.05, .012)))),
    "bite": ("Taking a bite", .44, lambda r: grains(r, .24, 20, 700, 4500, .011)),
    "slurp": ("A spoonful of soup or pasta", .32, lambda r: mix(*[(.04 * i, noise(r, .09, 400 + 170 * i, 1100 + 330 * i) * np.sin(np.pi * time(.09) / .09)) for i in range(7)], (.3, .6 * slide(500, 1000, .07, .03)))),
}


# --- loops that go on for as long as she does something ---

def wave_of(seconds, times, depth):
    """Louder and quieter a whole number of times, so that the loop joins up."""
    return 1 - depth / 2 + depth / 2 * np.sin(2 * np.pi * times * time(seconds) / seconds)


def drops(rng, seconds, count, low, high, gain=1.0):
    """Bubbles and drips scattered around a loop."""
    loop = np.zeros(int(seconds * SR))
    for _ in range(count):
        hz = rng.uniform(low, high)
        x = slide(hz, hz * rng.uniform(1.5, 2.2), .09, .03) * rng.uniform(.25, 1) * gain
        at = np.arange(len(x)) + rng.integers(len(loop))
        loop[at % len(loop)] += x
    return loop


def crackle(rng, seconds, count):
    loop = np.zeros(int(seconds * SR))
    for _ in range(count):
        x = noise(rng, .02, 2500, 9000) * hit(.02, .003) * rng.uniform(.2, 1)
        at = np.arange(len(x)) + rng.integers(len(loop))
        loop[at % len(loop)] += x
    return loop


LOOPS = {
    "scribble": ("Drawing", .16, lambda r: noise(r, 2, 1100, 4200) * wave_of(2, 17, .7)),
    "pour": ("Pouring something wet", .30, lambda r: .35 * noise(r, 2, 350, 2200) + drops(r, 2, 70, 350, 900, .5)),
    "powder": ("Pouring flour or sugar", .20, lambda r: noise(r, 2, 2200, 7500) * wave_of(2, 11, .35)),
    "stir": ("Whisking, stirring, spreading", .22, lambda r: noise(r, 2, 350, 1900) * wave_of(2, 6, .85) + drops(r, 2, 14, 300, 600, .3)),
    "roll": ("The rolling pin", .28, lambda r: noise(r, 2, 180, 800) * wave_of(2, 9, .5)),
    "bubble": ("Boiling water", .24, lambda r: drops(r, 3, 95, 220, 620, .7) + .12 * noise(r, 3, 250, 1200)),
    "siren": ("The police car, the fire engine and the ambulance", .12, lambda r: siren()),
    "brush": ("Brushing teeth, and washing with soap", .20, lambda r: noise(r, 2, 1600, 6000) * wave_of(2, 12, .9) + drops(r, 2, 10, 500, 900, .15)),
    "sizzle": ("The frying pan", .18, lambda r: .3 * noise(r, 3, 3000, 9000) + crackle(r, 3, 160)),
}


# --- tunes ---

class Tune:
    def __init__(self, where, bpm, meter, chords, leads, form, lead, arp, bass_line, voices, gains, drums="", swing=0, octaves=(4, 2)):
        self.__dict__.update({k: v for k, v in locals().items() if k != "self"})


TUNES = {
    "meadow": Tune(
        "The menu and the meadow: a calm waltz", 96, 3,
        {"A": "C Em F G Am F Dm G", "B": "F G Em Am F G C C"},
        {"A": "E5:1 G5:1 C6:1  B5:2 G5:1  A5:1.5 G5:.5 F5:1  D5:2 -:1  E5:1 A5:1 C6:1  A5:2 F5:1  D5:1 F5:1 A5:1  G5:2 -:1",
         "B": "A5:1 C6:1 A5:1  B5:1.5 A5:.5 G5:1  G5:1 B5:1 G5:1  E5:2 -:1  F5:1 A5:1 C6:1  B5:1 D6:1 B5:1  C6:2 G5:1  E5:2 -:1"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "R:.5 5:.5 8:.5 5:.5 3:.5 5:.5", "R:2 5:1", (flute, music_box, bass), (.30, .17, .34)),
    "drawing": Tune(
        "Drawing: slow and dreamy", 72, 4,
        {"A": "F Dm Bb C F Am Bb C", "B": "Dm Am Bb F Gm Dm C C"},
        {"A": "A5:2 C6:2  F5:3 -:1  D5:1 F5:1 Bb5:2  G5:3 -:1  C6:1.5 A5:.5 F5:2  E5:2 A5:2  F5:1 D5:1 F5:2  E5:1 G5:3",
         "B": "D6:2 A5:2  C6:1.5 A5:.5 E5:2  D5:1 F5:1 Bb5:2  A5:3 -:1  G5:1 Bb5:1 D6:2  A5:2 F5:2  G5:1 E5:1 C5:2  E5:3 -:1"},
        [("A", ""), ("A", "A"), ("B", "B")],
        "", "R:.5 5:.5 8:.5 5:.5 3:.5 5:.5 8:.5 5:.5", "R:2 5:2", (music_box, pluck, bass), (.30, .16, .30)),
    "kitchen": Tune(
        "The kitchen: bouncy", 112, 4,
        {"A": "G Em C D G Em Am D", "B": "C D G Em C D G G"},
        {"A": "G5:.5 B5:.5 D6:.5 B5:.5 G5:1 -:1  E5:.5 G5:.5 B5:.5 G5:.5 E5:1 -:1  C5:.5 E5:.5 G5:.5 E5:.5 C6:1 G5:1  A5:.5 F#5:.5 A5:.5 F#5:.5 D5:1 -:1 "
              "G5:.5 B5:.5 D6:.5 B5:.5 G5:1 D5:1  E5:.5 G5:.5 B5:1 G5:1 E5:1  A5:.5 C6:.5 E6:.5 C6:.5 A5:1 C6:1  D6:.5 C6:.5 A5:.5 F#5:.5 D5:1 -:1",
         "B": "E5:1 G5:.5 C6:.5 G5:1 E5:1  F#5:1 A5:.5 D6:.5 A5:1 F#5:1  G5:.5 A5:.5 B5:1 D6:1 B5:1  G5:1.5 E5:.5 B4:1 -:1 "
              "C5:.5 E5:.5 G5:1 C6:1 E6:1  D6:1 A5:1 F#5:1 D5:1  G5:1 B5:.5 D6:.5 G6:1 D6:1  B5:1 G5:1 -:2"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "-:.5 3:.5 -:.5 5:.5 -:.5 8:.5 -:.5 5:.5", "R:1 5:1 R:1 5:1", (marimba, pluck, bass), (.34, .16, .32), "-hwh-hwh", .1),
    "letters": Tune(
        "Writing letters: calm, so she can concentrate", 80, 4,
        {"A": "C Am F G C Am Dm G", "B": "F G Em Am F G C C"},
        {"A": "E5:1 G5:1 E5:2  C5:1 E5:1 A4:2  F5:1 A5:1 G5:1 F5:1  D5:3 -:1  E5:1 G5:1 C6:2  A5:1 G5:1 E5:2  F5:1 E5:1 D5:1 F5:1  G5:3 -:1",
         "B": "A5:2 C6:2  B5:1 G5:1 D5:2  G5:2 E5:2  C5:1 E5:1 A5:2  A5:1 F5:1 C5:2  D5:1 G5:1 B5:2  C6:2 G5:1 E5:1  C5:3 -:1"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "R:.5 5:.5 8:.5 5:.5 3:.5 5:.5 8:.5 5:.5", "R:2 5:2", (marimba, music_box, bass), (.30, .13, .30)),
    "words": Tune(
        "Writing words: cheerful and curious", 100, 4,
        {"A": "F C Dm Bb F C Bb C", "B": "Bb F Gm C Bb F C F"},
        {"A": "C5:.5 F5:.5 A5:1 F5:1 -:1  E5:.5 G5:.5 C6:1 G5:1 -:1  D5:.5 F5:.5 A5:1 D6:1 A5:1  Bb5:1 A5:.5 G5:.5 F5:1 -:1 "
              "A5:1 C6:1 A5:.5 F5:.5 C5:1  G5:1 C6:.5 Bb5:.5 G5:1 E5:1  D5:.5 F5:.5 Bb5:1 D6:1 Bb5:1  C6:1 G5:1 E5:1 -:1",
         "B": "D6:1 Bb5:1 F5:1 Bb5:1  C6:1 A5:1 F5:2  G5:.5 Bb5:.5 D6:1 Bb5:1 G5:1  E5:1 G5:1 C6:2 "
              "D6:1 C6:.5 Bb5:.5 F5:1 D5:1  F5:1 A5:1 C6:2  Bb5:1 G5:1 E5:1 C5:1  F5:3 -:1"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "R:.5 5:.5 8:.5 5:.5 3:.5 5:.5 8:.5 5:.5", "R:1 -:1 5:1 -:1", (flute, pluck, bass), (.26, .16, .30), "-h-h-h-h", .06),
    "numbers": Tune(
        "Writing digits: a soft march", 88, 4,
        {"A": "G D Em C G D C D", "B": "C G Am D C G D G"},
        {"A": "D5:1 G5:1 B5:1 G5:1  A5:1 F#5:1 D5:2  E5:1 G5:1 B5:1 G5:1  E5:3 -:1  D5:1 G5:1 B5:1 D6:1  A5:1 B5:1 A5:2  G5:1 E5:1 C5:1 E5:1  D5:3 -:1",
         "B": "E5:1 G5:1 C6:2  B5:1 G5:1 D5:2  C5:1 E5:1 A5:1 G5:1  F#5:3 -:1  G5:1 C6:1 E6:2  D6:1 B5:1 G5:2  A5:1 F#5:1 D5:1 F#5:1  G5:3 -:1"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "R:.5 5:.5 3:.5 5:.5 R:.5 5:.5 3:.5 5:.5", "R:1 -:1 5:1 -:1", (music_box, pluck, bass), (.26, .15, .30)),
    "sums": Tune(
        "Counting: light and thoughtful, with a ticking clock", 92, 4,
        {"A": "D Bm G A D Bm Em A", "B": "G D Em Bm G D A D"},
        {"A": "F#5:.5 A5:.5 D6:1 A5:2  F#5:.5 B5:.5 D6:1 B5:2  G5:.5 B5:.5 D6:1 B5:1 G5:1  A5:1 E5:1 C#5:1 -:1 "
              "F#5:.5 A5:.5 D6:1 A5:2  B5:1 F#5:1 D5:2  E5:.5 G5:.5 B5:1 G5:1 E5:1  A5:3 -:1",
         "B": "B5:1 D6:1 G5:2  A5:1 D6:1 F#5:2  G5:1 E5:1 B4:2  D5:1 F#5:1 B5:2  B5:1 D6:1 G6:1 D6:1  A5:1 F#5:1 D5:2  E5:1 A5:1 C#6:1 E6:1  D6:3 -:1"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "R:.5 5:.5 8:.5 5:.5 3:.5 5:.5 8:.5 5:.5", "R:2 5:2", (marimba, music_box, bass), (.28, .12, .30), "w---h---"),
    "reading": Tune(
        "Reading: light steps, looking around", 96, 4,
        {"A": "G C G D Em C Am D", "B": "C G Am Em C G D G"},
        {"A": "B4:.5 D5:.5 G5:1 D5:1 -:1  E5:.5 G5:.5 C6:1 G5:1 -:1  B5:1 A5:.5 G5:.5 D5:2  F#5:1 A5:1 D5:1 -:1 "
              "E5:.5 G5:.5 B5:1 G5:1 E5:1  C6:1 G5:1 E5:2  A5:.5 G5:.5 E5:1 C5:1 E5:1  D5:3 -:1",
         "B": "E5:1 G5:1 C6:1.5 B5:.5  D6:1 B5:1 G5:2  C6:1 A5:.5 E5:.5 A5:2  B5:1 G5:1 E5:2  "
              "G5:.5 C6:.5 E6:1 C6:1 G5:1  B5:1 D6:1 B5:1 G5:1  A5:1 F#5:1 D5:1 F#5:1  G5:3 -:1"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "R:.5 5:.5 3:.5 5:.5 8:.5 5:.5 3:.5 5:.5", "R:1 -:1 5:1 -:1", (pluck, music_box, bass), (.30, .12, .30), "-h-h-h-h", .05),
    "coloring": Tune(
        "Colouring: soft and unhurried", 70, 4,
        {"A": "D A Bm G D G Em A", "B": "G D Em Bm G A D D"},
        {"A": "F#5:2 A5:2  E5:3 -:1  D5:1 F#5:1 B5:2  A5:1 G5:1 B4:2  A5:2 F#5:1 D5:1  G5:1 B5:1 D6:2  B5:1 G5:1 E5:2  C#5:1 E5:3",
         "B": "B5:2 D6:1 B5:1  A5:1 F#5:1 D5:2  G5:1 B5:1 E5:2  F#5:3 -:1  B5:1 A5:1 G5:2  C#6:1 A5:1 E5:2  D5:1 F#5:1 A5:1 F#5:1  D5:3 -:1"},
        [("A", ""), ("A", "A"), ("B", "B")],
        "", "R:.5 5:.5 8:.5 5:.5 3:.5 5:.5 8:.5 5:.5", "R:2 5:2", (flute, pluck, bass), (.24, .16, .30)),
    "puzzle": Tune(
        "The puzzle: thinking, with a small smile", 84, 4,
        {"A": "C G Am F C Em Dm G", "B": "Am Em F C Dm Am G C"},
        {"A": "G5:1 E5:.5 G5:.5 C6:2  B5:1 G5:.5 B5:.5 D5:2  C6:1 A5:.5 C6:.5 E5:2  F5:1 A5:1 C5:1 -:1 "
              "G5:1 E5:.5 G5:.5 C6:2  B5:1 G5:1 E5:2  F5:1 D5:.5 F5:.5 A5:2  G5:1 D5:1 B4:1 -:1",
         "B": "E5:1 A5:1 C6:1 A5:1  B5:1 G5:1 E5:2  A5:1 F5:1 C5:1 F5:1  E5:1 G5:1 C5:2  D5:1 F5:1 A5:1 F5:1  E5:1 A5:1 C6:2  B5:1 G5:1 D5:1 F5:1  E5:1 C5:2 -:1"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "-:.5 3:.5 5:.5 3:.5 -:.5 3:.5 5:.5 3:.5", "R:2 5:2", (marimba, pluck, bass), (.30, .14, .32), "w-----h-"),
    "fire": Tune(
        "The fire engine: brave and bouncy", 104, 4,
        {"A": "C F C G Am F G C", "B": "F C G Am F C G C"},
        {"A": "G5:.5 G5:.5 E5:.5 G5:.5 C6:1 G5:1  A5:.5 A5:.5 F5:.5 A5:.5 C6:2  G5:.5 E5:.5 C5:.5 E5:.5 G5:1 E5:1  D5:1 G5:1 B4:1 -:1 "
              "C6:.5 C6:.5 A5:.5 C6:.5 E6:1 C6:1  A5:.5 C6:.5 A5:.5 F5:.5 C5:2  D5:.5 G5:.5 B5:.5 D6:.5 B5:1 G5:1  C6:2 -:2",
         "B": "C6:1 A5:.5 F5:.5 A5:2  G5:1 E5:.5 C5:.5 E5:2  D5:.5 E5:.5 G5:1 B5:1 D6:1  C6:1 A5:1 E5:1 -:1 "
              "F5:.5 A5:.5 C6:1 F6:1 C6:1  E6:1 C6:1 G5:2  B5:.5 A5:.5 G5:.5 F5:.5 D5:1 G5:1  C5:1 E5:1 C5:1 -:1"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "-:.5 3:.5 -:.5 5:.5 -:.5 8:.5 -:.5 5:.5", "R:1 5:1 R:1 5:1", (marimba, pluck, bass), (.30, .15, .32), "w-h-w-h-"),
    "police": Tune(
        "The police: tiptoeing after somebody", 108, 4,
        {"A": "Am Am Dm Am F G Em Am", "B": "C G Am Em F C G Am"},
        {"A": "A4:.5 -:.5 C5:.5 -:.5 E5:.5 -:.5 A5:1  G5:.5 -:.5 E5:.5 -:.5 C5:1 -:1  D5:.5 -:.5 F5:.5 -:.5 A5:.5 -:.5 D6:1  C6:1 A5:1 E5:1 -:1 "
              "F5:.5 A5:.5 C6:1 A5:.5 F5:.5 C5:1  G5:.5 B5:.5 D6:1 B5:1 G5:1  E5:.5 G5:.5 B5:1 G5:1 E5:1  A5:2 -:2",
         "B": "E5:.5 G5:.5 C6:1 G5:1 E5:1  D5:.5 G5:.5 B5:1 G5:1 D5:1  C5:.5 E5:.5 A5:1 E5:1 C5:1  B4:1 E5:1 G5:1 -:1 "
              "A5:.5 C6:.5 F6:1 C6:1 A5:1  G5:.5 C6:.5 E6:1 C6:1 G5:1  B5:1 G5:1 D5:1 B4:1  A4:2 -:2"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "R:.5 -:.5 5:.5 -:.5 8:.5 -:.5 5:.5 -:.5", "R:1 -:1 5:1 -:1", (pluck, marimba, bass), (.30, .12, .34), "w--h--h-", .08),
    "ambulance": Tune(
        "The ambulance: kind, and on its way", 100, 4,
        {"A": "F Bb F C Dm Bb C F", "B": "Bb F C Dm Bb F C C"},
        {"A": "C5:.5 F5:.5 A5:1 C6:1 A5:1  Bb5:1 A5:.5 G5:.5 F5:2  A5:.5 C6:.5 F6:1 C6:1 A5:1  G5:3 -:1 "
              "F5:.5 A5:.5 D6:1 A5:1 F5:1  Bb5:1 D6:1 Bb5:1 F5:1  E5:.5 G5:.5 C6:1 Bb5:1 G5:1  F5:3 -:1",
         "B": "D6:1 Bb5:.5 D6:.5 F6:2  C6:1 A5:.5 C6:.5 F5:2  E5:1 G5:1 Bb5:1 G5:1  A5:1 F5:1 D5:2 "
              "Bb5:.5 C6:.5 D6:1 Bb5:1 F5:1  A5:.5 Bb5:.5 C6:1 A5:1 F5:1  G5:1 C6:1 E5:1 G5:1  C6:2 -:2"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "-:.5 3:.5 5:.5 3:.5 -:.5 3:.5 5:.5 3:.5", "R:1 -:1 5:1 -:1", (music_box, pluck, bass), (.28, .14, .32), "w-h---h-", .05),
    "shop": Tune(
        "The shops: cheerful, with a skip in it", 116, 4,
        {"A": "C Am F G C Am Dm G", "B": "F C G Am F C G C"},
        {"A": "E5:.5 G5:.5 C6:1 G5:1 E5:1  A5:.5 C6:.5 E6:1 C6:1 A5:1  F5:.5 A5:.5 C6:1 A5:.5 F5:.5 A5:1  G5:2 D5:1 -:1 "
              "E5:.5 E5:.5 G5:1 C6:1 B5:1  A5:1 E5:1 C6:1 A5:1  F5:.5 A5:.5 D6:1 C6:1 A5:1  B5:1 A5:1 G5:1 -:1",
         "B": "A5:1 C6:1 F6:1 C6:1  G5:1 C6:1 E6:2  D6:1 B5:1 G5:1 B5:1  C6:2 A5:1 -:1 "
              "A5:.5 C6:.5 A5:1 F5:1 A5:1  G5:.5 C6:.5 G5:1 E5:1 G5:1  B5:1 D6:1 B5:1 G5:1  C6:2 -:2"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "R:.5 -:.5 5:.5 3:.5 8:.5 -:.5 5:.5 3:.5", "R:1 -:1 5:1 -:1", (marimba, pluck, bass), (.30, .13, .33), "w-h---h-", .08),
    "night": Tune(
        "Bedtime: a lullaby", 76, 3,
        {"A": "F Dm Bb C F Dm Gm C", "B": "Bb F Gm C Bb F C F"},
        {"A": "A5:2 F5:1  A5:2 F5:1  D5:1 F5:1 Bb5:1  G5:3  A5:2 C6:1  A5:1 F5:1 D5:1  Bb5:1 A5:1 G5:1  C5:3",
         "B": "D6:2 Bb5:1  C6:2 A5:1  Bb5:1 A5:1 G5:1  E5:2 G5:1  F5:1 Bb5:1 D6:1  C6:1 A5:1 F5:1  G5:2 E5:1  F5:3"},
        [("A", ""), ("A", "A"), ("B", "B"), ("A", "A")],
        "", "-:.5 3:.5 5:.5 8:.5 5:.5 3:.5", "R:2 5:1", (music_box, pluck, bass), (.30, .10, .24)),
}


def chord_hertz(chord, tone, octave):
    root, minor = re.match(r"([A-G][b#]?)(m?)$", chord).groups()
    return hertz(f"{root}{octave}") * 2 ** ({"R": 0, "3": 3 if minor else 4, "5": 7, "8": 12}[tone] / 12)


def render_tune(name, tune):
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    beat = 60 / tune.bpm
    bars = [(chord, i == 0, section) for section in tune.form for i, chord in enumerate(tune.chords[section[0]].split())]
    length = round(len(bars) * tune.meter * beat * SR)
    out = np.zeros(length)

    def place(sound, beats):
        off = beats % 1
        if tune.swing and abs(off - .5) < .01:
            beats += tune.swing
        # Not quite on time and not equally loud, like somebody playing. What rings past the end comes back at the start.
        start = int((beats * beat + rng.uniform(0, .008)) * SR)
        np.add.at(out, np.arange(start, start + len(sound)) % length, sound * rng.uniform(.85, 1.05))

    def play(score, bar, instrument, gain, pitch, sustain=1.0):
        at = bar * tune.meter
        for token in score.split():
            note, beats = token.split(":")
            if note != "-":
                place(instrument(pitch(note), float(beats) * beat * sustain) * gain, at)
            at += float(beats)
        return at - bar * tune.meter

    lead, arp, low = tune.voices
    shaker = noise(rng, .06, 4500, 11000) * hit(.06, .014) * .05
    wood = partials(1050, .08, [(1, 1, .02), (2.3, .4, .012)], .001) * .09
    for bar, (chord, first, (key, lead_key)) in enumerate(bars):
        if first and lead_key:
            beats = play(tune.leads[lead_key], bar, lead, tune.gains[0], hertz, .92)
            assert beats == len(tune.chords[key].split()) * tune.meter, (name, lead_key, beats)
        assert play(tune.arp, bar, arp, tune.gains[1], lambda n: chord_hertz(chord, n, tune.octaves[0])) == tune.meter
        assert play(tune.bass_line, bar, low, tune.gains[2], lambda n: chord_hertz(chord, n, tune.octaves[1])) == tune.meter
        for step, what in enumerate(tune.drums):
            if what in "hw":
                place(shaker if what == "h" else wood, bar * tune.meter + step * tune.meter / len(tune.drums))
    out = room(out, 1.1, .22, loop=True)
    return out * .1 / np.sqrt(np.mean(out ** 2))


# --- writing files ---

def level(x, peak, loop=False):
    x = x - x.mean()
    x = x / np.abs(x).max() * peak
    # Long sounds seem louder than short ones with the same peak.
    x *= min(1, .13 / np.sqrt(np.mean(x ** 2)))
    if not loop:
        fade = min(len(x), int(.004 * SR))
        x[-fade:] *= np.linspace(1, 0, fade)
    return x


def write_ogg(path, x, hashes):
    """Only when it changed: an encoder's output differs every time."""
    digest = hashlib.sha256((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes()).hexdigest()
    if path.exists() and hashes.get(path.name) == digest:
        return
    # In blocks: libsndfile's Vorbis writer crashes when given a long track in one call.
    with soundfile.SoundFile(path, "w", SR, 1, format="OGG", subtype="VORBIS", compression_level=.3) as f:
        for start in range(0, len(x), 4096):
            f.write(x[start:start + 4096])
    hashes[path.name] = digest


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    hashes = json.loads(HASHES.read_text()) if HASHES.exists() else {}
    rows = []

    def report(name, about, file, x):
        rows.append(f'<tr><td>{name}<td>{about}<td><audio controls preload="none" src="../core/audio/{file}"></audio>')
        print(f"{name:12}{len(x) / SR:7.2f}s  peak {np.abs(x).max():.2f}  rms {np.sqrt(np.mean(x ** 2)):.3f}")

    for name, tune in TUNES.items():
        x = render_tune(name, tune)
        write_ogg(OUT / f"music_{name}.ogg", x, hashes)
        report("music " + name, tune.where, f"music_{name}.ogg", x)
    for name, (about, peak, make) in LOOPS.items():
        x = level(make(np.random.default_rng(zlib.crc32(name.encode()))), peak, True)
        write_ogg(OUT / f"loop_{name}.ogg", x, hashes)
        report("loop " + name, about, f"loop_{name}.ogg", x)
    for name, (about, peak, make) in EFFECTS.items():
        x = level(make(np.random.default_rng(zlib.crc32(name.encode()))), peak)
        soundfile.write(OUT / f"{name}.wav", x, SR, subtype="PCM_16")
        report(name, about, f"{name}.wav", x)
    HASHES.write_text(json.dumps(hashes, indent=1) + "\n")
    (ROOT / "tools" / "sounds.html").write_text(
        "<!DOCTYPE html><meta charset=utf-8><title>Lekstugans ljud</title><style>body{font:18px sans-serif;margin:2em}td{padding:4px 16px}</style>"
        "<h1>Lekstugans ljud</h1><table>" + "\n".join(rows) + "</table>\n", encoding="utf-8")


if __name__ == "__main__":
    main()
