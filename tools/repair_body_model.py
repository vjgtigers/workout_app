"""Remove stray triangles from an existing body.bodymesh, without the source meshes.

Muscles lose their inside-out triangles; the skin also loses the loose fins and flaps around it
(see mesh_cleanup.py). build_body_model.py now does both itself, so a fresh build needs no repair.
This is for a model that was built before that, when the BodyParts3D downloads are not at hand.

Usage: python -I -B tools/repair_body_model.py [input [output]]
Both default to WorkoutApp/Resources/body.bodymesh, so the file is repaired in place.
The file layout is documented in BodyMesh.swift.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))  # `python -I` leaves the script's folder off the path.

from mesh_cleanup import clean_closed_surface, remove_inverted_faces  # noqa: E402

MODEL = ROOT / "WorkoutApp" / "Resources" / "body.bodymesh"


def read(data):
    """(header, [(entry, int16 positions, faces)]) from the bytes of a bodymesh file."""
    if data[:4] != b"BMSH" or struct.unpack_from("<I", data, 4)[0] != 1:
        raise SystemExit("not a version 1 bodymesh file")
    length = struct.unpack_from("<I", data, 8)[0]
    header = json.loads(data[12:12 + length])
    cursor = 12 + length
    parts = []
    for entry in header["parts"]:
        positions = np.frombuffer(data, "<i2", entry["vertexCount"] * 3, cursor).reshape(-1, 3)
        cursor += entry["vertexCount"] * 6
        faces = np.frombuffer(data, "<u2", entry["indexCount"], cursor).reshape(-1, 3)
        cursor += entry["indexCount"] * 2
        parts.append((entry, positions, faces.astype(np.int64)))
    if cursor != len(data):
        raise SystemExit("the file has bytes after its last part")
    return header, parts


def write(header, parts):
    body = bytearray()
    entries = []
    for entry, positions, faces in parts:
        entries.append({**entry, "vertexCount": len(positions), "indexCount": faces.size})
        body += positions.astype("<i2").tobytes() + faces.astype("<u2").tobytes()
    encoded = json.dumps({**header, "parts": entries}, separators=(",", ":")).encode("utf-8")
    return b"BMSH" + struct.pack("<II", 1, len(encoded)) + encoded + bytes(body)


def main():
    source = Path(sys.argv[1]) if len(sys.argv) > 1 else MODEL
    target = Path(sys.argv[2]) if len(sys.argv) > 2 else source
    original = source.read_bytes()
    header, parts = read(original)

    repaired, muscles_before, muscles_after, skin_before, skin_after = [], 0, 0, 0, 0
    for entry, positions, faces in parts:
        is_skin = entry["id"] == "skin"
        clean = clean_closed_surface if is_skin else remove_inverted_faces
        # int16 units are fine as float coordinates: only the shape of each triangle matters.
        kept, cleaned = clean(positions.astype(np.float64), faces)
        if len(cleaned) == 0:
            raise SystemExit(f"{entry['id']} {entry['side']} would be left with no triangles")
        if is_skin:
            skin_before, skin_after = len(faces), len(cleaned)
        else:
            muscles_before, muscles_after = muscles_before + len(faces), muscles_after + len(cleaned)
        repaired.append((entry, np.round(kept).astype(np.int16), cleaned))

    target.write_bytes(write(header, repaired))
    print(f"muscles: {muscles_before} -> {muscles_after} triangles "
          f"({100 * (muscles_before - muscles_after) / muscles_before:.1f}% removed)")
    print(f"skin: {skin_before} -> {skin_after} triangles")
    print(f"{len(original) / 1e6:.2f} MB -> {target.stat().st_size / 1e6:.2f} MB, wrote {target}")


if __name__ == "__main__":
    main()
