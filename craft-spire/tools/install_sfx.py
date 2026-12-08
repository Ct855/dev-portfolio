"""Build the game's one-shot WAVs from the CC0 sources in native/sfx/CREDITS.md."""

import argparse
import os
import re
import wave
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

import miniaudio
import numpy as np

GAME = Path(__file__).resolve().parents[1]
BANK = GAME / "native/sfx_bank.gd"
RATE = 22050


@dataclass(frozen=True)
class Sample:
    file: str
    pitch: float = 1.0
    gain_db: float = 0.0
    delay: float = 0.0
    start: float = 0.0
    length: float | None = None


def impact(kind, index, **options):
    return Sample(f"impact-sounds/Audio/impact{kind}_{index:03}.ogg", **options)


def rpg(name, **options):
    return Sample(f"rpg-audio/Audio/{name}.ogg", **options)


def cards(name, **options):
    return Sample(f"casino-audio/Audio/card-{name}.ogg", **options)


def ui(name, index, **options):
    return Sample(f"interface-sounds/Audio/{name}_{index:03}.ogg", **options)


def bigsound(number, **options):
    return Sample(f"bigsoundbank/{number:04}.wav", **options)


def clash(index, **options):
    return Sample(f"clash/sword_clash.{index}.ogg", **options)


def swish(name, **options):
    return Sample(f"oga-battle/battle_sound_effects/{name}.wav", **options)


def fantasy(name, **options):
    return Sample(f"oga-rpg/{name}.ogg", **options)


def liquid(name, **options):
    return Sample(f"oga-water/{name}.ogg", **options)


def bang(name, **options):
    return Sample(f"oga-bang/{name}.ogg", **options)


def electricity(name, **options):
    return Sample(f"oga-electric/{name}.wav", **options)


def fire(**options):
    return Sample("oga-campfire/fire.wav", **options)


def flame(**options):
    return Sample("oga-flame/fire-1.wav", **options)


def spark(name, **options):
    return Sample(f"oga-tesla/{name}.wav", **options)


# Each entry is one sample or a tuple of samples that form one audible variant.
PLAN = {
    "hit_slash": [
        (bigsound(2468, start=.078, length=.23, pitch=1.06),
         bigsound(2459, start=.099, length=.13, gain_db=-8, delay=.005)),
        bigsound(2466, start=.078, length=.24, pitch=1.12),
        bigsound(2467, start=.068, length=.21, pitch=.87),
    ],
    "hit_thrust": [
        bigsound(2464, start=.029, length=.15, pitch=1.13),
        bigsound(2467, start=.069, length=.16, pitch=1.20),
        (bigsound(2463, start=.050, length=.15),
         bigsound(2468, start=.080, length=.13, pitch=1.21, gain_db=-7, delay=.004)),
    ],
    "hit_heavy": [
        (bigsound(2466, start=.077, length=.30, pitch=.79),
         bigsound(1588, start=.021, length=.21, pitch=.82, gain_db=-8, delay=.005)),
        (bigsound(2468, start=.079, length=.31, pitch=.77),
         bigsound(2460, start=.071, length=.14, pitch=.88, gain_db=-10, delay=.006)),
    ],
    "hit_hammer_iron": [
        (bigsound(2468, start=.080, length=.29, pitch=.83),
         bigsound(3589, start=4.943, length=.16, pitch=.83, gain_db=-9, delay=.007)),
        (bigsound(2466, start=.078, length=.27, pitch=.83),
         impact("Metal_heavy", 1, pitch=.88, gain_db=-6, delay=.006)),
    ],
    "hit_hammer_wood": [
        (bigsound(1588, start=.022, length=.26, pitch=.88),
         bigsound(2468, start=.080, length=.22, pitch=.86, gain_db=-5, delay=.006)),
        (bigsound(1589, start=.343, length=.29, pitch=.90),
         bigsound(2466, start=.078, length=.21, pitch=.89, gain_db=-5, delay=.006)),
    ],
    "hit_hammer_stone": [
        (impact("Mining", 0, pitch=.94, length=.26),
         bigsound(2468, start=.079, length=.25, pitch=.82, gain_db=-4, delay=.007)),
        (impact("Mining", 2, pitch=.96, length=.28),
         bigsound(2466, start=.079, length=.25, pitch=.81, gain_db=-4, delay=.007)),
    ],
    "hit_shield": [
        (bigsound(2466, start=.079, length=.24, pitch=.86),
         bigsound(1588, start=.022, length=.21, pitch=.91, gain_db=-4, delay=.007)),
        (bigsound(2468, start=.079, length=.25, pitch=.84),
         bigsound(1589, start=.026, length=.23, pitch=.91, gain_db=-4, delay=.007)),
    ],
    "block_perfect": [clash(1), clash(4)],
    "guard_raise": [(rpg("metalLatch"), rpg("clothBelt2", gain_db=-7, delay=.014))],
    "armor_crack": [(impact("Plate_heavy", 2), fantasy("stones_04", gain_db=-4, delay=.028))],
    "execute": [
        (bigsound(2468, start=.078, length=.34, pitch=.73),
         bigsound(2460, start=.070, length=.17, pitch=.85, gain_db=-8, delay=.006)),
    ],
    "whoosh_wide": [swish("swish_3", pitch=.87), swish("swish_4", pitch=.85)],
    "bow_release": [swish("Bow")],
    "sling_release": [(swish("swish_2", pitch=1.19), rpg("clothBelt", gain_db=-11))],
    "rope_trap": [(rpg("creak1", pitch=1.20), rpg("clothBelt", gain_db=-6, delay=.045))],
    "fuse_burn": [(fantasy("spell_fire_05", pitch=1.12), fire(start=1.60, length=.46, gain_db=-8))],
    "explosion": [bang("bang_03", pitch=.88), bang("bang_06", pitch=.92)],
    "hit_splash": [liquid("splash_03"), liquid("splash_06", pitch=.95)],
    "elem_oil": [liquid("slime_03", pitch=.91), liquid("slime_09", pitch=.86)],
    "elem_poison": [
        (liquid("bubble_01", pitch=1.20, length=.34), liquid("slime_04", gain_db=-7)),
        (liquid("bubble_02", pitch=.89), liquid("slime_07", gain_db=-7)),
    ],
    "elem_fire": [
        (flame(start=.39, length=.41), fire(start=1.57, length=.39, gain_db=-7)),
        (flame(start=.97, length=.43, pitch=1.07), fire(start=12.83, length=.40, gain_db=-7)),
    ],
    "elem_shock": [
        spark("continuousspark", length=.179, pitch=1.13),
        (spark("continuousspark", start=.029, length=.167, pitch=1.10),
         spark("spark", start=.124, length=.092, pitch=1.13, gain_db=-6, delay=.060)),
    ],
    "oil_ignite": [(fantasy("spell_fire_01", pitch=.90), bang("fw_01", gain_db=-8, delay=.028))],
    "poison_blast": [(liquid("splash_04", pitch=.90), liquid("bubble_01", pitch=.82, gain_db=-4, delay=.035))],
    "chain_zap": [
        (spark("spark", start=.126, length=.093),
         spark("continuousspark", length=.205, pitch=1.03, gain_db=-3, delay=.017)),
        (spark("continuousspark", start=.024, length=.185, pitch=.92),
         spark("spark", start=.125, length=.095, pitch=1.10, gain_db=-5, delay=.085)),
    ],
    "hit_thunder": [
        (spark("spark", start=.127, length=.109, pitch=.88),
         electricity("crackleelectricityloop", start=.085, length=.34, gain_db=-2, delay=.030)),
        (spark("continuousspark", length=.21, pitch=.84),
         electricity("snaploop", start=.28, length=.31, gain_db=-4, delay=.032)),
    ],
    "dot_poison": [liquid("bubble_03", length=.27), liquid("bubble_02", pitch=1.35, length=.24)],
    "dot_burn": [
        (flame(start=.43, length=.584), fire(start=1.33, length=.59, gain_db=-6)),
        (flame(start=1.72, length=.597, pitch=.97), fire(start=15.37, length=.59, gain_db=-6)),
    ],
    "counter_blade": [
        (bigsound(2464, start=.029, length=.18, pitch=1.04),
         bigsound(2466, start=.079, length=.16, pitch=1.03, gain_db=-6, delay=.004)),
    ],
    "reflect_ding": [fantasy("item_gem_01", pitch=1.13)],
    "thorns_tick": [
        bigsound(2461, start=.055, length=.115, pitch=1.20),
        bigsound(2464, start=.030, length=.120, pitch=1.18),
    ],
    "acid_hit": [(liquid("splash_02", pitch=1.10, length=.38), liquid("bubble_03", gain_db=-8, delay=.046))],
    "self_loss": [(impact("Soft_heavy", 1, pitch=.87), rpg("cloth1", gain_db=-8))],
    "hurt_player": [
        (bigsound(2466, start=.077, length=.147, pitch=.94),
         rpg("cloth2", length=.16, gain_db=-9, delay=.012)),
        (bigsound(2468, start=.077, length=.151, pitch=.94),
         rpg("cloth1", length=.16, gain_db=-9, delay=.011)),
    ],
    "hurt_enemy": [
        (impact("Soft_medium", 0, pitch=.96, length=.14),
         bigsound(2464, start=.030, length=.11, pitch=.86, gain_db=-10, delay=.007)),
        (impact("Soft_medium", 3, pitch=.91, length=.15),
         bigsound(2467, start=.070, length=.11, pitch=.91, gain_db=-10, delay=.007)),
    ],
    "enemy_wood_shield": [impact("Plank_medium", 1, pitch=.83), impact("Plank_medium", 3, pitch=.91)],
    "enemy_rust_iron": [impact("Plate_heavy", 1, pitch=.88), impact("Metal_heavy", 4, pitch=.84)],
    "enemy_thief_blade": [bigsound(2467, start=.069, length=.19, pitch=1.08)],
    "enemy_thief_sand": [(fantasy("stones_03", pitch=1.42, length=.37), swish("swish_2", gain_db=-8))],
    "enemy_slime_soft": [
        (liquid("slime_05", pitch=.90), impact("Soft_medium", 4, gain_db=-7, delay=.015)),
        (liquid("slime_08", pitch=.94), impact("Soft_medium", 3, gain_db=-8, delay=.018)),
    ],
    "enemy_slime_ignite": [(fantasy("spell_fire_06", pitch=1.05), liquid("slime_06", gain_db=-10))],
    "enemy_fire_body": [(impact("Soft_heavy", 3, pitch=.82), flame(start=.40, length=.43, gain_db=-4, delay=.015))],
    "enemy_fire_spray": [
        (flame(start=.38, length=.60, pitch=1.09),
         fire(start=1.45, length=.49, gain_db=-6), swish("swish_4", gain_db=-12)),
    ],
    "enemy_fire_breath": [
        (flame(start=1.03, length=.62, pitch=.96),
         fire(start=12.90, length=.59, gain_db=-5), swish("swish_3", pitch=.91, gain_db=-13)),
    ],
    "enemy_crawler": [
        (fantasy("creature_misc_03", pitch=.94, length=.32), impact("Plate_medium", 0, gain_db=-5)),
        (fantasy("creature_misc_05", pitch=1.06, length=.34), impact("Plate_medium", 4, gain_db=-5)),
    ],
    "enemy_hound_bite": [
        (fantasy("creature_misc_06", pitch=.93, length=.37), impact("Punch_medium", 4, gain_db=-6, delay=.022)),
        (fantasy("creature_hurt_02", pitch=.92, length=.33), impact("Soft_heavy", 2, gain_db=-6, delay=.020)),
    ],
    "enemy_hound_roar": [fantasy("creature_roar_03", pitch=.90, length=.72)],
    "enemy_leech_pierce": [
        (bigsound(2464, start=.030, length=.16, pitch=1.05),
         liquid("slime_01", gain_db=-6, delay=.016)),
    ],
    "enemy_leech_acid": [(liquid("splash_06", pitch=.80), liquid("bubble_03", gain_db=-5, delay=.036))],
    "enemy_hammer_heavy": [
        (bigsound(2468, start=.079, length=.33, pitch=.76),
         impact("Mining", 1, pitch=.87, length=.24, gain_db=-6, delay=.010)),
        (bigsound(2466, start=.079, length=.32, pitch=.75),
         impact("Metal_heavy", 3, pitch=.79, length=.22, gain_db=-7, delay=.010)),
    ],
    "enemy_pressure_valve": [(fantasy("spell_fire_04", pitch=1.42, length=.52), rpg("metalLatch", gain_db=-6))],
    "enemy_priest_flame": [(flame(start=.94, length=.59), fire(start=15.00, length=.55, gain_db=-5))],
    "boss_furnace_hammer": [
        (bigsound(2468, start=.079, length=.36, pitch=.72),
         bigsound(3589, start=28.971, length=.23, pitch=.78, gain_db=-7, delay=.005)),
        (bigsound(2466, start=.078, length=.37, pitch=.74),
         bigsound(3590, start=8.563, length=.24, pitch=.78, gain_db=-8, delay=.006)),
    ],
    "boss_slag_vent": [(fantasy("stones_02", pitch=.96), fantasy("spell_fire_05", pitch=1.15, gain_db=-4))],
    "boss_overload": [(bang("cannon_02", pitch=.84), fantasy("spell_fire_03", length=.86, gain_db=-5, delay=.026))],
    "abyss_charge": [electricity("chargestart", pitch=.82, length=.86)],
    "abyss_release": [(electricity("powerdown", pitch=1.34, length=.70), fantasy("spell_fire_01", gain_db=-8))],
    "abyss_overpressure": [(bang("cannon_01", pitch=.80), electricity("hit", length=.58, gain_db=-5, delay=.035))],
    "abyss_chain_hammer": [
        (bigsound(2468, start=.079, length=.34, pitch=.73),
         fantasy("chain_01", pitch=.91, length=.29, gain_db=-6, delay=.028)),
        (bigsound(2466, start=.079, length=.34, pitch=.73),
         fantasy("chain_03", pitch=.91, length=.32, gain_db=-6, delay=.029)),
    ],
    "windup_charge": [(fantasy("chain_02", pitch=.77), rpg("creak3", gain_db=-7, delay=.018))],
    "enemy_steal": [(rpg("handleSmallLeather2"), rpg("handleCoins2", gain_db=-7, delay=.028))],
    "enemy_crush": [(impact("Mining", 3, pitch=.83), fantasy("stones_04", gain_db=-5, delay=.036))],
    "enemy_slag_fill": [(fantasy("stones_01", pitch=.82), fire(start=1.74, length=.48, gain_db=-6))],
    "dodge": [(swish("swish_2", pitch=1.12), rpg("cloth3", gain_db=-9))],
    "buff": [fantasy("spell_01", pitch=1.20, length=.39)],
    "debuff": [electricity("powerdown", pitch=1.28, length=.39)],
    "fall": [(impact("Soft_heavy", 0, pitch=.83), fantasy("stones_04", gain_db=-10, delay=.034))],
    "fuse": [(fantasy("spell_02", pitch=.91), fantasy("item_gem_02", gain_db=-6, delay=.13))],
    "forge": [
        (bigsound(3589, start=3.621, length=.198, pitch=.93, gain_db=-3),
         bigsound(3589, start=3.926, length=.212, pitch=.91, gain_db=-1.5, delay=.207),
         bigsound(3589, start=28.972, length=.421, pitch=.90, delay=.435)),
    ],
    "upgrade": [bigsound(3589, start=20.077, length=.420, pitch=.84)],
    "click": [ui("click", 1, length=.060)],
    "select": [ui("select", 1)],
    "tile": [impact("Wood_light", 2)],
    "play": [cards("shove-3", pitch=1.12, length=.22)],
    "route": [rpg("bookFlip1", pitch=1.03, length=.34)],
    "end": [cards("fan-1", pitch=1.30, length=.36)],
    "rest": [fire(start=.99, length=.86)],
    "shop": [(rpg("doorOpen_1", length=.56), fantasy("item_gem_02", gain_db=-10, delay=.18))],
    "draw": [cards("slide-1"), cards("slide-5", pitch=1.03)],
    "discard": [cards("place-1"), cards("place-4", pitch=1.08, length=.18)],
    "shuffle": [cards("shuffle", pitch=1.12, start=.46, length=.92)],
    "gold": [rpg("handleCoins2", length=.50)],
    "reward": [(impact("Bell_heavy", 2, pitch=.99, length=.52), fantasy("item_gem_04", gain_db=-6, delay=.070))],
    "heal": [fantasy("item_gem_03", pitch=1.04, length=.29)],
    "victory": [Sample("oga-jingle/winfretless.ogg", length=2.17)],
    "defeat": [electricity("powerdown", pitch=.94, length=1.38)],
}

QUIET = {"click", "select", "tile", "play", "draw", "discard", "route", "end"}
DETAIL = {"dot_poison", "thorns_tick", "elem_oil", "elem_poison", "guard_raise", "hurt_player",
          "hurt_enemy", "dodge", "buff", "debuff", "rest", "shop", "heal", "fuse", "whoosh_wide"}
HEAVY = {"execute", "explosion", "boss_furnace_hammer", "boss_overload", "abyss_overpressure",
         "abyss_chain_hammer", "hit_thunder", "hit_heavy", "hit_hammer_iron", "forge", "upgrade"}
MAX_SECONDS = {
    "draw": .16, "discard": .20, "hit_slash": .232, "hit_thrust": .155,
    "hit_heavy": .36, "hit_hammer_iron": .32, "hit_hammer_wood": .30, "hit_hammer_stone": .31,
    "hit_shield": .29, "block_perfect": .39, "shuffle": .82, "forge": .98, "upgrade": .55,
    "execute": .42, "explosion": 1.06, "hit_thunder": .43, "fuse_burn": 1.06,
    "dot_burn": .64, "elem_fire": .45, "chain_zap": .25, "elem_shock": .21,
    "hurt_player": .198, "hurt_enemy": .172,
    "boss_overload": 1.15, "boss_furnace_hammer": .93, "boss_slag_vent": .94,
    "abyss_charge": 1.02, "abyss_overpressure": 1.06, "abyss_chain_hammer": 1.02,
    "enemy_hound_roar": .83, "enemy_fire_breath": .95, "enemy_slime_ignite": .88,
    "poison_blast": .80, "rest": .87, "victory": 2.17, "defeat": 1.46,
}


def db(value):
    return 10.0 ** (value / 20.0)


@lru_cache(maxsize=160)
def decode(path):
    data = miniaudio.decode_file(str(path), output_format=miniaudio.SampleFormat.FLOAT32,
                                 nchannels=1, sample_rate=RATE)
    return np.asarray(data.samples, dtype=np.float64)


def fade(samples, attack=.002, release=.035):
    out = samples.copy()
    lead = min(round(attack * RATE), out.size // 2)
    tail = min(round(release * RATE), out.size // 2)
    if lead:
        out[:lead] *= np.linspace(0, 1, lead)
    if tail:
        out[-tail:] *= np.linspace(1, 0, tail)
    return out


def normalise(samples, active_db, peak_db):
    peak = np.max(np.abs(samples))
    if peak < 1e-7:
        raise ValueError("Source audio is silent")
    window = min(samples.size, round(.035 * RATE))
    energy = np.r_[0.0, np.cumsum(samples * samples)]
    active_rms = np.sqrt(np.max(energy[window:] - energy[:-window]) / window)
    return samples * min(db(active_db) / active_rms, db(peak_db) / peak)


def layer(source_dir, clip):
    data = decode(source_dir / clip.file)
    start = round(clip.start * RATE)
    stop = start + round(clip.length * RATE) if clip.length else len(data)
    data = data[start:stop]
    if data.size < 16:
        raise ValueError(f"Empty clip from {clip.file}")
    peak = np.max(np.abs(data))
    onset = np.flatnonzero(np.abs(data) > peak * db(-33))
    tail = np.flatnonzero(np.abs(data) > peak * db(-45))
    if not onset.size:
        raise ValueError(f"Silent clip from {clip.file}")
    data = data[max(0, onset[0] - round(.004 * RATE)):tail[-1] + round(.035 * RATE)]
    if clip.pitch != 1:
        positions = np.arange(0, data.size - 1, clip.pitch)
        data = np.interp(positions, np.arange(data.size), data)
    return normalise(fade(data), -15, -3) * db(clip.gain_db)


def render(source_dir, cue, variant):
    clips = (variant,) if isinstance(variant, Sample) else variant
    parts = [(round(clip.delay * RATE), layer(source_dir, clip)) for clip in clips]
    mix = np.zeros(max(offset + len(data) for offset, data in parts))
    for offset, data in parts:
        mix[offset:offset + len(data)] += data
    limit = round(MAX_SECONDS.get(cue, .74) * RATE)
    mix = fade(mix[:limit], release=.048 if len(mix) > limit else .024)
    if cue in QUIET:
        return normalise(mix, -24, -12)
    if cue in DETAIL:
        return normalise(mix, -20, -8)
    if cue in HEAVY:
        return normalise(mix, -12.5, -2)
    return normalise(mix, -15.5, -4)


def cue_files():
    cues = {}
    for line in BANK.read_text(encoding="utf-8").splitlines():
        match = re.match(r'\s*"(\w+)": \[(.*)\],$', line)
        if match:
            cues[match[1]] = re.findall(r'sfx/(\w+\.wav)', match[2])
    return cues


def write_wav(path, samples):
    pcm = np.round(samples * 32767).astype("<i2")
    with wave.open(str(path), "wb") as wav:
        wav.setparams((1, 2, RATE, len(pcm), "NONE", "not compressed"))
        wav.writeframes(pcm.tobytes())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=Path(os.getenv("SFX_SRC", GAME / "_sfx_dl")))
    parser.add_argument("--output-dir", type=Path, default=GAME / "native/sfx")
    args = parser.parse_args()
    cues = cue_files()
    if cues.keys() != PLAN.keys():
        raise SystemExit(f"Bank and source plan differ: {sorted(cues.keys() ^ PLAN.keys())}")

    rendered = {}
    for cue, files in cues.items():
        variants = PLAN[cue]
        if len(files) != len(variants):
            raise SystemExit(f"{cue}: expected {len(files)} variants, got {len(variants)}")
        for file, variant in zip(files, variants):
            try:
                rendered[file] = render(args.source_dir, cue, variant)
            except Exception as error:
                raise SystemExit(f"{file}: {error}") from error

    args.output_dir.mkdir(parents=True, exist_ok=True)
    for file, samples in rendered.items():
        write_wav(args.output_dir / file, samples)
    print(f"Rendered {len(rendered)} WAV files for {len(cues)} cues.")


if __name__ == "__main__":
    main()
