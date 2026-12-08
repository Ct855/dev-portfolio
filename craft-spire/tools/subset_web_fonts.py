"""Make the game's redistributable Web UI fonts from the upstream Noto SC fonts."""

import argparse
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont


def game_characters(root):
    characters = {chr(value) for value in range(0x20, 0x7F)}
    for source in root.joinpath("native").glob("*.gd"):
        characters.update(source.read_text(encoding="utf-8"))
    characters.update(root.joinpath("project.godot").read_text(encoding="utf-8"))
    # Cover the common GB2312 characters so small additions to the UI can use the same fonts.
    for lead in range(0xB0, 0xD8):
        for trail in range(0xA1, 0xFF):
            characters.update(bytes((lead, trail)).decode("gb2312", errors="ignore"))
    return {ord(character) for character in characters if character.isprintable()}


def write_font(source, destination, characters, family, weight):
    with TTFont(source) as original:
        font = instantiateVariableFont(original, {"wght": weight}) if "fvar" in original else original
        options = subset.Options()
        options.name_IDs = ["*"]
        options.name_languages = ["*"]
        subsetter = subset.Subsetter(options=options)
        subsetter.populate(unicodes=characters)
        subsetter.subset(font)
        bold = weight >= 700
        style = "Bold" if bold else "Regular"
        postscript = f"{family.replace(' ', '')}-{style}"
        names = {1: family, 2: style, 3: postscript, 4: f"{family} {style}", 6: postscript, 16: family, 17: style}
        for record in font["name"].names[:]:
            if record.nameID in names:
                font["name"].setName(
                    names[record.nameID], record.nameID, record.platformID, record.platEncID, record.langID
                )
        font.save(destination)
    print(f"{destination.name}: {destination.stat().st_size:,} bytes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sans", type=Path, help="original Noto Sans SC font")
    parser.add_argument("serif", type=Path, help="original Noto Serif SC font")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    output = root / "native" / "fonts"
    output.mkdir(exist_ok=True)
    characters = game_characters(root)
    write_font(args.sans, output / "ui-sans.fontbin", characters, "Zhurong UI Sans", 500)
    write_font(args.serif, output / "ui-serif.fontbin", characters, "Zhurong UI Serif", 700)


if __name__ == "__main__":
    main()
