"""Remove the inside-out triangles from an existing body.bodymesh, without the source meshes.

build_body_model.py now does this itself, so a fresh build needs no repair. This is for a model that
was built before that, when the BodyParts3D downloads are not at hand. The skin is left alone: it is
drawn from the front only, so its few inside-out triangles never show.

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

from mesh_cleanup import remove_inverted_faces  # noqa: E402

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

    repaired, removed, total = [], 0, 0
    for entry, positions, faces in parts:
        total += len(faces)
        if entry["id"] != "skin":
            # int16 units are fine as float coordinates: only the sign of each triangle matters.
            kept, faces_kept = remove_inverted_faces(positions.astype(np.float64), faces)
            removed += len(faces) - len(faces_kept)
            if len(faces_kept) == 0:
                raise SystemExit(f"{entry['id']} {entry['side']} would be left with no triangles")
            positions, faces = kept.astype(np.int16), faces_kept
        repaired.append((entry, positions, faces))

    target.write_bytes(write(header, repaired))
    print(f"removed {removed} of {total} triangles ({100 * removed / total:.1f}%); "
          f"{len(original) / 1e6:.2f} MB -> {target.stat().st_size / 1e6:.2f} MB, wrote {target}")


if __name__ == "__main__":
    main()
