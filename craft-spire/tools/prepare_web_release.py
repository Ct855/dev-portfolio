"""Prepare a single-threaded Godot Web export for static hosting."""

import argparse
import gzip
import hashlib
import json
import shutil
from pathlib import Path


PART_SIZE = 12 * 1024 * 1024
PLACEHOLDER = "<!-- COMPRESSED_ASSETS -->"
MIME_TYPES = {"index.wasm": "application/wasm", "index.pck": "application/octet-stream"}


def prepare(source, output, root):
    if source == output or source in output.parents or output in source.parents:
        raise ValueError("Use separate export and hosting directories.")
    html = (source / "index.html").read_text(encoding="utf-8")
    if PLACEHOLDER not in html:
        raise ValueError("Export the Web preset as index.html with the project's Web shell.")
    output.mkdir(parents=True, exist_ok=True)
    files = {}
    for name, mime in MIME_TYPES.items():
        original = source / name
        compressed = gzip.compress(original.read_bytes(), compresslevel=6, mtime=0)
        prefix = f"{original.stem}-{original.suffix[1:]}-{hashlib.sha256(compressed).hexdigest()[:12]}"
        parts = []
        for index, offset in enumerate(range(0, len(compressed), PART_SIZE)):
            part = f"{prefix}-{index}.part"
            (output / part).write_bytes(compressed[offset : offset + PART_SIZE])
            parts.append(part)
        files[name] = {"length": original.stat().st_size, "mime": mime, "parts": parts}
        print(f"{name}: {len(compressed):,} transfer bytes across {len(parts)} file(s)")

    manifest = json.dumps(files, separators=(",", ":"))
    loader = (
        f'<script id="compressed-assets" type="application/json">{manifest}</script>\n'
        '\t<script src="web-transport.js"></script>'
    )
    (output / "index.html").write_text(html.replace(PLACEHOLDER, loader), encoding="utf-8")
    for name in ("index.js", "index.audio.worklet.js", "index.audio.position.worklet.js"):
        shutil.copyfile(source / name, output / name)
    shutil.copyfile(root / "native" / "web_transport.js", output / "web-transport.js")

    licenses = output / "licenses"
    licenses.mkdir(exist_ok=True)
    for license_file in (root / "native" / "fonts").glob("OFL-*.txt"):
        shutil.copyfile(license_file, licenses / license_file.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, help="directory containing the Godot export")
    parser.add_argument("output", type=Path, help="static hosting directory")
    args = parser.parse_args()
    prepare(args.source.resolve(), args.output.resolve(), Path(__file__).resolve().parents[1])


if __name__ == "__main__":
    main()
