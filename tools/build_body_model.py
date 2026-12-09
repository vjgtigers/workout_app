"""Build WorkoutApp/Resources/body.bodymesh from the downloaded BodyParts3D meshes.

Each muscle mesh is welded, simplified, lightly smoothed and merged with the other meshes of the
same muscle and side. Simplifying turns some triangles inside out, so the finished muscles have
those removed (mesh_cleanup.py); left in, they show as dark triangles. The skin also loses the loose
fins and flaps around it, which show through its see-through surface. BodyParts3D uses
millimetres with z up and the front toward -y; the app uses metres with y up and the front toward
+z, keeping the body's own left on +x.

Usage: python -I -B tools/build_body_model.py
The file layout is documented in BodyMesh.swift.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))  # `python -I` leaves the script's folder off the path.

from bodyparts3d import select_parts  # noqa: E402
from mesh_cleanup import clean_closed_surface, remove_inverted_faces  # noqa: E402

DATA_DIR = ROOT / "downloads" / "bodyparts3d"
OUTPUT = ROOT / "WorkoutApp" / "Resources" / "body.bodymesh"
METERS_PER_UNIT = 0.0001
ATTRIBUTION = (
    "BodyParts3D, (c) The Database Center for Life Science (2008 Life Science Integrated Database "
    "Center), licensed under CC Attribution-Share Alike 2.1 Japan. Simplified and grouped."
)
# Grid cell in millimetres: finer for small muscles so fingers and neck keep their shape.
CELL_RANGE = (2.5, 8.0)
CELL_PER_ROOT_AREA = 1 / 17
SKIN_CELL = 8.0
SKIN_VOXEL = 3.0
# The scan is anatomically complete. The skin is only a see-through outline in a fitness app, so the
# groin is replaced with a smooth panel. Source millimetres; GROIN_PROFILE is (height, front depth).
SMOOTH_GROIN = True
GROIN_HALF_WIDTH = 75
GROIN_PROFILE = [(695, -148), (800, -170)]
GROIN_PANEL_DEPTH = 45
SIDE_ORDER = {"left": 0, "right": 1, "center": 2}
# These end in flat tendon sheets that wrap over the rectus abdominis and would hide it completely.
SHEATH_MUSCLES = {"externalObliques", "internalObliques", "transverseAbdominis"}
SHEATH_BIN = 4.0


def read_stl(path):
    """Triangles of a binary STL file as an (n, 3, 3) array."""
    raw = path.read_bytes()
    count = struct.unpack_from("<I", raw, 80)[0]
    if len(raw) != 84 + 50 * count:
        raise ValueError(f"{path.name} is not a binary STL file")
    record = np.dtype([("normal", "<f4", 3), ("corners", "<f4", (3, 3)), ("extra", "<u2")])
    return np.frombuffer(raw, dtype=record, offset=84, count=count)["corners"].astype(np.float64)


def weld(triangles):
    """Merge identical corners into shared vertices."""
    corners = np.round(triangles.reshape(-1, 3), 3)
    vertices, inverse = np.unique(corners, axis=0, return_inverse=True)
    return vertices, inverse.reshape(-1, 3)


def face_cross(vertices, faces):
    first, second, third = (vertices[faces[:, corner]] for corner in range(3))
    return np.cross(second - first, third - first)


def surface_area(vertices, faces):
    return np.linalg.norm(face_cross(vertices, faces), axis=1).sum() / 2


def drop_unused(vertices, faces):
    used, remapped = np.unique(faces, return_inverse=True)
    return vertices[used], remapped.reshape(-1, 3)


def unit_normals(vertices, faces, rounds=3):
    """Vertex normals averaged over neighbours, which hides the scan's stair-stepping."""
    cross = face_cross(vertices, faces)
    normals = np.zeros_like(vertices)
    for corner in range(3):
        np.add.at(normals, faces[:, corner], cross)
    for _ in range(rounds):
        normals /= np.maximum(np.linalg.norm(normals, axis=1), 1e-12)[:, None]
        spread = normals.copy()
        for corner in range(3):
            np.add.at(spread, faces[:, corner], normals[faces[:, (corner + 1) % 3]])
        normals = spread
    return normals / np.maximum(np.linalg.norm(normals, axis=1), 1e-12)[:, None]


def simplify(vertices, faces, cell):
    """Quadric vertex clustering: nearby vertices merge into one placed to best fit the old faces.

    A grid cell holding two opposite-facing surfaces keeps one vertex for each, so the two sides
    of a thin sheet of muscle stay apart instead of collapsing into each other.
    """
    cells = np.floor(vertices / cell).astype(np.int64)
    _, first, spot = np.unique(cells, axis=0, return_index=True, return_inverse=True)
    spot = spot.reshape(-1)
    normals = unit_normals(vertices, faces)
    opposite = np.einsum("ij,ij->i", normals, normals[first][spot]) < -0.3
    grouped = np.column_stack([cells, opposite])
    keys, cluster = np.unique(grouped, axis=0, return_inverse=True)
    keys = keys[:, :3]
    cluster = cluster.reshape(-1)
    count = len(keys)

    cross = face_cross(vertices, faces)
    length = np.linalg.norm(cross, axis=1)
    keep = length > 1e-12
    normal = cross[keep] / length[keep, None]
    weight = length[keep] / 2
    offset = -np.einsum("ij,ij->i", normal, vertices[faces[keep, 0]])

    quadratic = np.zeros((count, 3, 3))
    linear = np.zeros((count, 3))
    face_quadratic = weight[:, None, None] * normal[:, :, None] * normal[:, None, :]
    face_linear = (weight * offset)[:, None] * normal
    for corner in range(3):
        target = cluster[faces[keep, corner]]
        np.add.at(quadratic, target, face_quadratic)
        np.add.at(linear, target, face_linear)

    mean = np.zeros((count, 3))
    np.add.at(mean, cluster, vertices)
    mean /= np.bincount(cluster, minlength=count)[:, None]

    # A small pull toward the mean keeps flat and straight regions solvable.
    pull = (0.05 * np.trace(quadratic, axis1=1, axis2=2) + 1e-9)[:, None]
    system = quadratic + pull[:, :, None] * np.eye(3)
    placed = np.linalg.solve(system, (pull * mean - linear)[:, :, None])[:, :, 0]
    placed = np.clip(placed, keys * cell - cell / 4, (keys + 1) * cell + cell / 4)

    merged = cluster[faces]
    distinct = (merged[:, 0] != merged[:, 1]) & (merged[:, 1] != merged[:, 2]) & (merged[:, 0] != merged[:, 2])
    merged = merged[distinct]
    # Rotate each triple to start at its lowest index: removes repeats but keeps winding.
    lowest = merged.argmin(axis=1)[:, None]
    merged = np.take_along_axis(merged, (lowest + np.arange(3)) % 3, axis=1)
    return drop_unused(placed, np.unique(merged, axis=0))


def smooth(vertices, faces, rounds=3):
    """Taubin smoothing, which removes stair-stepping without shrinking the shape."""
    edges = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    edges = np.unique(np.sort(edges, axis=1), axis=0)
    ends = np.concatenate([edges, edges[:, ::-1]])
    degree = np.maximum(np.bincount(ends[:, 0], minlength=len(vertices)), 1)[:, None]
    for _ in range(rounds):
        for factor in (0.5, -0.53):
            total = np.zeros_like(vertices)
            np.add.at(total, ends[:, 0], vertices[ends[:, 1]])
            vertices = vertices + factor * (total / degree - vertices)
    return vertices


def components(vertex_count, faces):
    """A label per vertex; vertices joined by faces share a label."""
    labels = np.arange(vertex_count)
    while True:
        lowest = labels[faces].min(axis=1)
        updated = labels.copy()
        np.minimum.at(updated, faces.ravel(), np.repeat(lowest, 3))
        updated = updated[updated]
        if np.array_equal(updated, labels):
            return labels
        labels = updated


def signed_volume(vertices, faces):
    first, second, third = (vertices[faces[:, corner]] for corner in range(3))
    return np.einsum("ij,ij->i", first, np.cross(second, third)).sum() / 6


def orient_outward(vertices, faces):
    """Flip any closed piece whose faces point inward, so lighting is right."""
    labels = components(len(vertices), faces)[faces[:, 0]]
    faces = faces.copy()
    for label in np.unique(labels):
        piece = labels == label
        centered = vertices - vertices[faces[piece]].reshape(-1, 3).mean(axis=0)
        if signed_volume(centered, faces[piece]) < 0:
            faces[piece] = faces[piece][:, ::-1]
    return faces


def solid_volume(vertices, faces):
    """Voxels occupied by the body: everything open space outside cannot reach."""
    corners = vertices[faces]
    origin = vertices.min(axis=0) - 4 * SKIN_VOXEL
    shape = tuple(((vertices.max(axis=0) - origin) // SKIN_VOXEL).astype(int) + 5)
    shell = np.zeros(shape, dtype=bool)
    # Sample every triangle finely enough that it leaves no gap for the flood fill to leak through.
    longest = np.linalg.norm(corners - np.roll(corners, 1, axis=1), axis=2).max(axis=1)
    steps = np.maximum(np.ceil(longest / (0.6 * SKIN_VOXEL)).astype(int), 1)
    for count in np.unique(steps):
        i, j = np.meshgrid(np.arange(count + 1), np.arange(count + 1))
        inside = i + j <= count
        weights = np.stack([count - i[inside] - j[inside], i[inside], j[inside]], axis=1) / count
        points = np.einsum("sw,twc->tsc", weights, corners[steps == count]).reshape(-1, 3)
        shell[tuple(((points - origin) // SKIN_VOXEL).astype(int).T)] = True
    open_space, _ = ndimage.label(~shell)
    return open_space != open_space[0, 0, 0], origin


def smooth_groin(solid, origin):
    """Give the front of the groin one smooth surface that meets the body on either side."""
    x, y, z = (origin[axis] + (np.arange(solid.shape[axis]) + 0.5) * SKIN_VOXEL for axis in range(3))
    heights, depths = zip(*GROIN_PROFILE)
    columns = np.flatnonzero(np.abs(x) < GROIN_HALF_WIDTH)
    levels = np.flatnonzero((z > heights[0]) & (z < heights[-1]))
    # The first solid voxel from the front, just outside each side of the panel.
    sides = np.array([
        [y[solid[column, :, level].argmax()] for level in levels]
        for column in (columns[0] - 1, columns[-1] + 1)
    ])
    sides = ndimage.gaussian_filter1d(sides, sigma=4, axis=1)
    across = np.linspace(0, 1, len(columns))[:, None]
    beside = (1 - across) * sides[0] + across * sides[1]
    # Follow the sides at the edges and the clean profile in the middle.
    middle = 1 - (2 * across - 1) ** 2
    front = ((1 - middle) * beside + middle * np.interp(z[levels], heights, depths))[:, None, :]

    strip = np.ix_(columns, np.arange(len(y)), levels)
    depth = y[None, :, None]
    solid[strip] = (depth >= front) & (solid[strip] | (depth < front + GROIN_PANEL_DEPTH))


def surface_nets(field, level, origin, spacing):
    """A closed triangle mesh around the region where `field` exceeds `level`."""
    inside = field > level
    offsets = np.array([(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    size = np.array(field.shape) - 1
    filled = sum(
        inside[i:size[0] + i, j:size[1] + j, k:size[2] + k].astype(np.int8) for i, j, k in offsets
    )
    active = (filled > 0) & (filled < 8)

    # One vertex per cell the surface passes through, at the average of its edge crossings.
    cells = np.argwhere(active)
    total = np.zeros((len(cells), 3))
    crossings = np.zeros(len(cells))
    for first in offsets:
        for axis in range(3):
            if first[axis]:
                continue
            second = first + np.eye(3, dtype=int)[axis]
            low = field[tuple((cells + first).T)]
            high = field[tuple((cells + second).T)]
            crosses = (low > level) != (high > level)
            fraction = (level - low[crosses]) / (high[crosses] - low[crosses])
            total[crosses] += first + fraction[:, None] * (second - first)
            crossings[crosses] += 1
    vertices = origin + (cells + total / crossings[:, None] + 0.5) * spacing

    vertex_of = np.full(active.shape, -1)
    vertex_of[active] = np.arange(len(cells))
    triangles = []
    for axis in range(3):
        u, v = (axis + 1) % 3, (axis + 2) % 3
        step = np.eye(3, dtype=int)[axis]
        changes = np.diff(inside, axis=axis)
        points = np.argwhere(changes)
        interior = (points[:, u] >= 1) & (points[:, v] >= 1) & (points[:, u] < size[u]) & (points[:, v] < size[v])
        points = points[interior]
        du, dv = np.eye(3, dtype=int)[u], np.eye(3, dtype=int)[v]
        quad = np.stack([vertex_of[tuple((points - shift).T)] for shift in (du + dv, dv, 0 * du, du)], axis=1)
        outward_is_forward = inside[tuple(points.T)] & ~inside[tuple((points + step).T)]
        quad[~outward_is_forward] = quad[~outward_is_forward][:, ::-1]
        triangles += [quad[:, [0, 1, 2]], quad[:, [0, 2, 3]]]
    return drop_unused(vertices, np.concatenate(triangles))


def load_part(part_id, cell=None):
    vertices, faces = weld(read_stl(DATA_DIR / "stl" / f"{part_id}.stl"))
    if cell is None:
        cell = float(np.clip(np.sqrt(surface_area(vertices, faces)) * CELL_PER_ROOT_AREA, *CELL_RANGE))
    vertices, faces = simplify(vertices, faces, cell)
    vertices = smooth(vertices, faces)
    return vertices, orient_outward(vertices, faces)


def load_skin(part_id):
    """A clean outer surface. The source mesh is a thick shell with a detailed inner lining."""
    vertices, faces = weld(read_stl(DATA_DIR / "stl" / f"{part_id}.stl"))
    solid, origin = solid_volume(vertices, faces)
    print(f"  body volume: {solid.sum() * SKIN_VOXEL ** 3 / 1e6:.1f} litres")
    if SMOOTH_GROIN:
        smooth_groin(solid, origin)
    field = ndimage.gaussian_filter(solid.astype(np.float32), sigma=1.0)
    vertices, faces = surface_nets(field, 0.5, origin, SKIN_VOXEL)
    vertices, faces = simplify(vertices, faces, SKIN_CELL)
    return smooth(vertices, faces), faces


def merge(meshes):
    offsets = np.cumsum([0] + [len(vertices) for vertices, _ in meshes[:-1]])
    return (
        np.concatenate([vertices for vertices, _ in meshes]),
        np.concatenate([faces + offset for (_, faces), offset in zip(meshes, offsets)]),
    )


def front_depth(vertices, origin, shape):
    """The frontmost depth of a surface in each (across, height) bin; infinite where it is absent."""
    depth = np.full(shape, np.inf)
    spot = ((vertices[:, [0, 2]] - origin) // SHEATH_BIN).astype(int)
    np.minimum.at(depth, (spot[:, 0], spot[:, 1]), vertices[:, 1])
    return ndimage.minimum_filter(depth, size=3)


def uncover_rectus(meshes):
    """Remove the parts of the abdominal wall that lie in front of the rectus abdominis."""
    rectus = np.concatenate([vertices for (muscle, _), (vertices, _) in meshes.items() if muscle == "rectusAbdominis"])
    origin = rectus[:, [0, 2]].min(axis=0)
    shape = tuple(((rectus[:, [0, 2]].max(axis=0) - origin) // SHEATH_BIN).astype(int) + 1)
    depth = front_depth(rectus, origin, shape)
    for key, (vertices, faces) in meshes.items():
        if key[0] not in SHEATH_MUSCLES:
            continue
        centers = vertices[faces].mean(axis=1)
        spot = ((centers[:, [0, 2]] - origin) // SHEATH_BIN).astype(int)
        over = ((spot >= 0) & (spot < shape)).all(axis=1)
        covering = np.zeros(len(faces), dtype=bool)
        covering[over] = centers[over, 1] < depth[spot[over, 0], spot[over, 1]] + 6
        meshes[key] = drop_unused(vertices, faces[~covering])
        print(f"  uncovered rectus abdominis: removed {covering.sum()} faces of {key[0]} {key[1]}")


def to_app_axes(vertices, floor, depth_center):
    """Millimetres (x, y back, z up) to metres (x, y up, z front), standing on y = 0."""
    return np.stack([vertices[:, 0], vertices[:, 2] - floor, depth_center - vertices[:, 1]], axis=1) / 1000


def encode(parts):
    """`parts` is [(id, side, vertices in metres, faces)]."""
    header = {"metersPerUnit": METERS_PER_UNIT, "attribution": ATTRIBUTION, "parts": []}
    body = bytearray()
    for name, side, vertices, faces in parts:
        if len(vertices) > 0xFFFF:
            raise ValueError(f"{name} {side}: {len(vertices)} vertices do not fit 16-bit indices")
        units = np.round(vertices / METERS_PER_UNIT)
        if np.abs(units).max() > 0x7FFF:
            raise ValueError(f"{name} {side}: position out of range")
        header["parts"].append(
            {"id": name, "side": side, "vertexCount": len(vertices), "indexCount": faces.size}
        )
        body += units.astype("<i2").tobytes()
        body += faces.astype("<u2").tobytes()
    encoded = json.dumps(header, separators=(",", ":")).encode("utf-8")
    return b"BMSH" + struct.pack("<II", 1, len(encoded)) + encoded + bytes(body)


def main():
    selected, missing, skin_id = select_parts(DATA_DIR)
    if missing:
        raise SystemExit(f"muscle_map.json names without a mesh: {missing}")

    groups = {}
    for muscle, side, part_id, _ in selected:
        groups.setdefault((muscle, side), []).append(part_id)
    order = list(dict.fromkeys(muscle for muscle, _, _, _ in selected))

    skin_vertices, skin_faces = load_skin(skin_id)
    floor = skin_vertices[:, 2].min()
    depth_center = (skin_vertices[:, 1].min() + skin_vertices[:, 1].max()) / 2

    meshes = {}
    for number, key in enumerate(sorted(groups, key=lambda k: (order.index(k[0]), SIDE_ORDER[k[1]])), start=1):
        meshes[key] = merge([load_part(part_id) for part_id in groups[key]])
        if number % 20 == 0:
            print(f"  simplified {number}/{len(groups)} muscle groups", flush=True)
    uncover_rectus(meshes)
    for key, (vertices, faces) in meshes.items():
        meshes[key] = remove_inverted_faces(vertices, faces)
    parts = [(*key, to_app_axes(vertices, floor, depth_center), faces) for key, (vertices, faces) in meshes.items()]
    # After `floor` and `depth_center` are taken, so the skin stays where it was.
    skin_vertices, skin_faces = clean_closed_surface(skin_vertices, skin_faces)
    parts.append(("skin", "center", to_app_axes(skin_vertices, floor, depth_center), skin_faces))

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_bytes(encode(parts))
    muscle_triangles = sum(len(faces) for name, _, _, faces in parts if name != "skin")
    print(f"wrote {OUTPUT.relative_to(ROOT)}: {len(parts)} parts, {muscle_triangles} muscle triangles, "
          f"{len(skin_faces)} skin triangles, {OUTPUT.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
