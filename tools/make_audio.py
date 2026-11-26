"""Renders every sound in assets/audio for Tiny Train Town.

All audio is synthesised from scratch by tools/audiokit.py (no samples, no
third-party recordings), so it is original and reproducible:

    python3 tools/make_audio.py          # needs numpy, scipy, soundfile

Sound effects are 16-bit mono WAV; the music loop is stereo Ogg Vorbis.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

import audiokit as ak

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
KEY = 67  # G4 - the travelling tune is in G major, so every chime agrees with the music
fx = ak.SFX(key=KEY, voice="xylo", scale="major")
low = ak.SFX(key=KEY - 12, voice="pizz", scale="major")
bell = ak.SFX(key=KEY + 12, voice="bell", scale="major")


def mono(parts):
    return ak._mono(parts)


SOUNDS = {
    # --- interface (tap layer)
    "tap": (low.tap(), dict(loud_db=-19)),
    "back": (low.back(), dict(loud_db=-19)),
    "toggle_on": (low.toggle(True), dict(loud_db=-19, max_len=0.25)),
    "toggle_off": (low.toggle(False), dict(loud_db=-19, max_len=0.25)),
    "clunk": (mono([(fx.thud(), 0.0, 0.0), (fx.tick(), 0.03, -4.0)]), dict(loud_db=-19, max_len=0.35)),
    # --- the work of the train (success layer)
    "collect": (mono([(fx.pop(0), 0.0, 0.0), (fx.pop(2), 0.06, -2.0)]), dict(loud_db=-18, max_len=0.35)),
    "coin": (bell.coin(), dict(loud_db=-17, verb=0.12)),
    "load": (mono([(fx.splash(), 0.0, -4.0), (fx.thud(), 0.05, -2.0)]), dict(loud_db=-18, max_len=0.6)),
    "deliver": (mono([(fx.stamp(), 0.0, 0.0), (bell.chime(2), 0.08, -3.0)]), dict(loud_db=-16, max_len=0.8, verb=0.2)),
    "contract": (bell.win(), dict(loud_db=-15, verb=0.3)),
    "couple": (mono([(fx.thud(), 0.0, 0.0), (fx.tick(), 0.04, 0.0), (bell.chime(4), 0.14, -4.0)]), dict(loud_db=-16, max_len=0.7, verb=0.15)),
    "whistle": (mono([(bell.chime(4), 0.0, 0.0), (bell.chime(4), 0.22, -2.0)]), dict(loud_db=-16, max_len=1.0, verb=0.25)),
    "arrive": (bell.success(), dict(loud_db=-16, verb=0.25)),
    # --- refusals (failure layer: gentle)
    "nope": (low.error(), dict(loud_db=-22, max_len=0.3)),
}

# Ambience layer: a light travelling tune with a steady clackety rhythm.
THEME = dict(
    bpm=112, root=43, mode="major", bars=16, seed=1010, prog=[0, 3, 4, 0, 5, 3, 1, 4],
    reverb=dict(decay=1.1, bright=0.55, wet_db=-12), peak_db=-5.0,
    tracks=[
        dict(type="pad", gain=-27, send=0.4, kw=dict(cutoff=1400.0)),
        dict(type="bass", pattern="rootfifth", gain=-14),
        dict(type="arp", inst="pizz", pattern="broken8", gain=-19, oct=1, send=0.25),
        dict(type="melody", inst="xylo", style="calm", gain=-18, oct=1, send=0.3),
        dict(type="drums", pattern="shaker", gain=-20),
    ],
)


def main():
    os.makedirs(OUT, exist_ok=True)
    print(f"{'sound':16s} {'sec':>5s} {'peak':>7s} {'rms':>7s} {'centroid':>9s}")
    for name, (raw, opts) in SOUNDS.items():
        x = ak.finish_sfx(raw, **opts)
        assert np.isfinite(x).all() and len(x) > 200, name
        ak.save_wav(os.path.join(OUT, name + ".wav"), x)
        st = ak.stats(x)
        print(f"{name:16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")
    song = ak.Song(THEME).render()
    assert np.isfinite(song).all()
    ak.save_ogg(os.path.join(OUT, "theme.ogg"), song)
    st = ak.stats(song)
    print(f"{'theme (music)':16s} {st['sec']:5.2f} {st['peak_db']:7.1f} {st['rms_db']:7.1f} {st['centroid_hz']:9d}")


if __name__ == "__main__":
    main()
