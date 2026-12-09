"""Mesh clean-up shared by build_body_model.py and repair_body_model.py. Needs only numpy."""
import numpy as np

# How far a triangle must face the same way as the smooth normals at its corners (1 is exactly,
# 0 is edge-on). A triangle seen edge-on has no visible area, and the margin keeps 32-bit rounding
# in the app from tipping one back over the line.
MIN_FACING = 0.02
# At a few vertices the triangles around them point in opposite directions and their normals nearly
# cancel. The smooth normal there is then arbitrary, and the app, adding in 32 bits, picks a
# different one than this script does. This is the share of the triangles' combined size that must
# survive the addition; fewer than 1 vertex in 30,000 falls below it.
MIN_COHERENCE = 0.05


def remove_inverted_faces(vertices, faces, max_rounds=12):
    """Drop triangles that face against the surface around them.

    Simplifying a mesh by merging nearby vertices turns a few percent of its triangles inside out.
    Most end up hidden inside the muscle, but the app lights every vertex with a smooth normal
    averaged from all the triangles that share it, and a triangle seen from its back is lit with
    that normal reversed. One that surfaces therefore draws as a dark triangle. A triangle counts as
    inverted when its own normal points away from the average smooth normal of its three corners.

    Simplifying also leaves many thin sheets as two identical triangles back to back. Their normals
    cancel, and drawn together the two sides fight over the same pixels. Of each such pair the
    copy that agrees with its neighbours is kept, so the sheet stays.

    Triangles at a vertex whose surrounding normals cancel out (MIN_COHERENCE) go too: it has no
    smooth normal to light them with.

    Dropping a triangle changes the average at its corners, so this repeats until nothing is left
    to drop (it settles within about eight rounds). Works in any unit. Returns (vertices, faces) with the
    vertices that nothing uses any more removed.
    """
    for _ in range(max_rounds):
        if len(faces) == 0:
            break
        corners = vertices[faces]
        cross = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
        length = np.linalg.norm(cross, axis=1)
        smooth = np.zeros_like(vertices)
        size = np.zeros(len(vertices))
        for corner in range(3):
            np.add.at(smooth, faces[:, corner], cross)
            np.add.at(size, faces[:, corner], length)
        coherence = np.linalg.norm(smooth, axis=1) / np.maximum(size, 1e-300)
        smooth /= np.maximum(np.linalg.norm(smooth, axis=1), 1e-300)[:, None]
        facing = np.einsum("ij,ij->i", cross, smooth[faces].mean(axis=1)) / np.maximum(length, 1e-300)

        # Pairs first. While both are there they cancel, so the facing of each says which one
        # follows the surface around it; once one is gone the other is judged on its own.
        _, same, uses = np.unique(np.sort(faces, axis=1), axis=0, return_inverse=True, return_counts=True)
        same = same.reshape(-1)
        best_first = np.lexsort((-facing, same))
        starts_group = np.concatenate([[True], same[best_first][1:] != same[best_first][:-1]])
        extra = np.zeros(len(faces), dtype=bool)
        extra[best_first[~starts_group]] = True
        if extra.any():
            faces = faces[~extra]
            continue

        # A triangle with no area has no side to face, so it goes too.
        bad = (facing < MIN_FACING) | (length <= 1e-6 * np.median(length))
        bad |= (coherence[faces] < MIN_COHERENCE).any(axis=1)
        if not bad.any():
            break
        faces = faces[~bad]

    used, remapped = np.unique(faces, return_inverse=True)
    return vertices[used], remapped.reshape(-1, 3)
