"""Draw the generated body model to PNG files so it can be checked without a Mac.

Usage: python -I -B tools/render_body_preview.py <output-dir> [muscle ...]
Muscles named on the command line are drawn highlighted, over a faint body.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

MODEL = Path(__file__).resolve().parent.parent / "WorkoutApp" / "Resources" / "body.bodymesh"
BACKGROUND = np.array([24, 26, 30], dtype=np.float64)
MUSCLE_COLOR = np.array([176, 92, 82], dtype=np.float64)
DIM_COLOR = np.array([105, 100, 100], dtype=np.float64)
HIGHLIGHT_COLOR = np.array([255, 120, 40], dtype=np.float64)
SKIN_COLOR = np.array([200, 170, 150], dtype=np.float64)
VIEWS = {"front": 0, "side": -90, "back": 180, "quarter": 35}
HEIGHT = 1500
PIXELS_PER_METER = 850


def load(path):
    data = path.read_bytes()
    version, length = struct.unpack_from("<II", data, 4)
    assert data[:4] == b"BMSH" and version == 1
    header = json.loads(data[12:12 + length])
    cursor = 12 + length
    parts = []
    for entry in header["parts"]:
        vertices = np.frombuffer(data, "<i2", entry["vertexCount"] * 3, cursor).reshape(-1, 3)
        cursor += entry["vertexCount"] * 6
        faces = np.frombuffer(data, "<u2", entry["indexCount"], cursor).reshape(-1, 3)
        cursor += entry["indexCount"] * 2
        parts.append((entry["id"], entry["side"], vertices * header["metersPerUnit"], faces.astype(np.int64)))
    assert cursor == len(data)
    return parts


def vertex_normals(vertices, faces):
    corners = vertices[faces]
    face = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    normals = np.zeros_like(vertices)
    for corner in range(3):
        np.add.at(normals, faces[:, corner], face)
    return normals / np.maximum(np.linalg.norm(normals, axis=1), 1e-12)[:, None]


def rotation(degrees):
    angle = np.radians(degrees)
    return np.array([[np.cos(angle), 0, np.sin(angle)], [0, 1, 0], [-np.sin(angle), 0, np.cos(angle)]])


def rasterize(screen, depth, shade, colors, width):
    """Z-buffered triangles, grouped by size so each group is drawn in one array operation."""
    image = np.tile(BACKGROUND, (HEIGHT * width, 1))
    nearest = np.full(HEIGHT * width, -np.inf)
    low = np.floor(screen.min(axis=1)).astype(np.int64)
    span = (np.ceil(screen.max(axis=1)).astype(np.int64) - low).max(axis=1) + 1

    for size in np.unique(span):
        group = np.flatnonzero(span == size)
        offsets = np.stack(np.meshgrid(np.arange(size), np.arange(size)), axis=-1).reshape(-1, 2)
        pixels = low[group][:, None, :] + offsets[None, :, :]
        a, b, c = (screen[group, corner][:, None, :] for corner in range(3))
        point = pixels + 0.5
        area = (b[..., 0] - a[..., 0]) * (c[..., 1] - a[..., 1]) - (b[..., 1] - a[..., 1]) * (c[..., 0] - a[..., 0])
        area = np.where(np.abs(area) < 1e-12, 1e-12, area)
        second = ((point[..., 0] - a[..., 0]) * (c[..., 1] - a[..., 1])
                  - (point[..., 1] - a[..., 1]) * (c[..., 0] - a[..., 0])) / area
        third = ((b[..., 0] - a[..., 0]) * (point[..., 1] - a[..., 1])
                 - (b[..., 1] - a[..., 1]) * (point[..., 0] - a[..., 0])) / area
        weights = np.stack([1 - second - third, second, third], axis=-1)
        inside = (weights >= -1e-6).all(axis=-1)
        inside &= (pixels[..., 0] >= 0) & (pixels[..., 0] < width) & (pixels[..., 1] >= 0) & (pixels[..., 1] < HEIGHT)
        triangle, sample = np.nonzero(inside)
        index = pixels[triangle, sample, 1] * width + pixels[triangle, sample, 0]
        chosen = weights[triangle, sample]
        z = (chosen * depth[group[triangle]]).sum(axis=1)
        light = (chosen * shade[group[triangle]]).sum(axis=1)
        np.maximum.at(nearest, index, z)
        front = z >= nearest[index]
        image[index[front]] = colors[group[triangle[front]]] * light[front, None]
    return image.reshape(HEIGHT, width, 3)


def draw(parts, degrees, color_of, width):
    turn = rotation(degrees)
    screen, depth, shade, colors = [], [], [], []
    light = np.array([0.3, 0.4, 0.87])
    for name, side, vertices, faces in parts:
        color = color_of(name)
        if color is None:
            continue
        placed = vertices @ turn.T
        normals = vertex_normals(vertices, faces) @ turn.T
        points = np.stack([width / 2 + placed[:, 0] * PIXELS_PER_METER,
                           HEIGHT - 40 - placed[:, 1] * PIXELS_PER_METER], axis=1)
        brightness = 0.25 + 0.75 * np.clip(normals @ light, 0, 1)
        screen.append(points[faces])
        depth.append(placed[faces, 2])
        shade.append(brightness[faces])
        colors.append(np.tile(color, (len(faces), 1)))
    return rasterize(np.concatenate(screen), np.concatenate(depth), np.concatenate(shade),
                     np.concatenate(colors), width)


def save_sheet(images, path):
    Image.fromarray(np.clip(np.concatenate(images, axis=1), 0, 255).astype(np.uint8)).save(path)
    print("wrote", path)


def main():
    output = Path(sys.argv[1])
    output.mkdir(parents=True, exist_ok=True)
    wanted = set(sys.argv[2:])
    parts = load(MODEL)

    if wanted:
        unknown = wanted - {name for name, *_ in parts}
        if unknown:
            raise SystemExit(f"not in the model: {sorted(unknown)}")
        color_of = lambda name: None if name == "skin" else (HIGHLIGHT_COLOR if name in wanted else DIM_COLOR)
        save_sheet([draw(parts, VIEWS[view], color_of, 620) for view in ("front", "quarter", "back")],
                   output / "highlight.png")
        return

    def shade_of(name):
        if name == "skin":
            return None
        # A slightly different tone per muscle shows where one ends and the next begins.
        return MUSCLE_COLOR * (0.75 + 0.5 * (sum(map(ord, name)) % 11) / 10)

    save_sheet([draw(parts, VIEWS[view], shade_of, 620) for view in ("front", "side", "back")],
               output / "muscles.png")
    skin_only = lambda name: SKIN_COLOR if name == "skin" else None
    save_sheet([draw(parts, VIEWS[view], skin_only, 620) for view in ("front", "side", "back")],
               output / "skin.png")


if __name__ == "__main__":
    main()
