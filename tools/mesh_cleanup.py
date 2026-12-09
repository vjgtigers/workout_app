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
# A triangle that fills a hole must agree with the surface around it by this much.
MIN_FILL_FACING = 0.3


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
    to drop (it settles within about eight rounds). Works in any unit. Returns (vertices, faces)
    with the vertices that nothing uses any more removed.
    """
    for _ in range(max_rounds):
        if len(faces) == 0:
            break
        length, coherence, facing = surface_stats(vertices, faces)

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

    return drop_unused(vertices, faces)


def surface_stats(vertices, faces):
    """For the app's lighting: per triangle its `length` (twice its area), how well it `facing`
    agrees with the smooth normals at its corners (1 to -1), and per vertex how `coherence`
    survives adding up the triangles around it (1 when they all point one way, 0 when they cancel).
    """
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
    return length, coherence, facing


def drop_unused(vertices, faces):
    used, remapped = np.unique(faces, return_inverse=True)
    return vertices[used], remapped.reshape(-1, 3)


def connected_pieces(faces):
    """A number for each triangle; triangles in the same piece share a chain of two-sided edges.

    An edge that three or more triangles share does not join them: those are fins and flaps
    sticking out of a surface, and each one counts as a piece of its own.
    """
    edges = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    owner = np.tile(np.arange(len(faces)), 3)
    ends = np.sort(edges, axis=1)
    order = np.lexsort((ends[:, 1], ends[:, 0]))
    ends, owner = ends[order], owner[order]
    repeats = (ends[1:] == ends[:-1]).all(axis=1)
    start = np.flatnonzero(np.concatenate([[True], ~repeats]))
    run = np.diff(np.concatenate([start, [len(ends)]]))
    first = start[run == 2]
    left, right = owner[first], owner[first + 1]

    piece = np.arange(len(faces))
    while True:
        lowest = np.minimum(piece[left], piece[right])
        spread = piece.copy()
        np.minimum.at(spread, left, lowest)
        np.minimum.at(spread, right, lowest)
        spread = spread[spread]
        if np.array_equal(spread, piece):
            return piece
        piece = spread


def fill_small_holes(vertices, faces, max_edges=16):
    """Close each hole in a surface that is ringed by at most `max_edges` edges.

    A hole is filled with a fan of triangles around the middle of its rim, wound to match the
    surface around it. Bigger holes, and rims that touch themselves, are left alone.
    """
    count = len(vertices)
    edges = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
    forward = edges[:, 0].astype(np.int64) * count + edges[:, 1]
    backward = edges[:, 1].astype(np.int64) * count + edges[:, 0]
    # A rim edge has no triangle on its far side, so nothing runs the other way along it.
    rim = edges[~np.isin(backward, forward)]
    after = {}
    for start, end in rim:
        after[start] = -1 if start in after else end  # two rims through one vertex: ambiguous

    new_vertices, new_faces, seen = [], [], set()
    for start in after:
        if start in seen:
            continue
        loop, here = [], start
        while here >= 0 and here not in seen and len(loop) <= max_edges:
            seen.add(here)
            loop.append(here)
            here = after.get(here, -1)
        if here != start or len(loop) < 3 or len(loop) > max_edges:
            continue
        if len(loop) == 3:
            new_faces.append([loop[1], loop[0], loop[2]])
            continue
        middle = count + len(new_vertices)
        new_vertices.append(vertices[loop].mean(axis=0))
        new_faces += [[loop[(i + 1) % len(loop)], loop[i], middle] for i in range(len(loop))]

    if not new_faces:
        return vertices, faces
    return np.concatenate([vertices, np.array(new_vertices).reshape(-1, 3)]), np.concatenate([faces, new_faces])


def clean_closed_surface(vertices, faces, min_piece=100, max_hole=16, max_rounds=4):
    """Clean a surface that should be one closed shell, such as the skin.

    Removes inside-out triangles (see remove_inverted_faces), then every loose piece smaller than
    `min_piece` triangles, then closes the small holes that leaves. The skin is drawn see-through, so
    a fin or flap that sticks out of it, or one on the far side of the body that faces the viewer,
    shows up as a stray triangle.

    The whole sequence repeats until it changes nothing, because a fill changes the surface the next
    fill is judged against. That makes the result stable: running it on its own output does nothing.
    """
    for _ in range(max_rounds):
        count = len(faces)
        vertices, faces = _clean_once(vertices, faces, min_piece, max_hole)
        if len(faces) == count:
            break
    return vertices, faces


def _clean_once(vertices, faces, min_piece, max_hole):
    for _ in range(6):
        vertices, faces = remove_inverted_faces(vertices, faces)
        piece = connected_pieces(faces)
        big = np.bincount(piece)[piece] >= min_piece
        if big.all():
            break
        faces = faces[big]
    surface_count = len(faces)
    vertices, faces = fill_small_holes(vertices, faces, max_hole)
    # Some holes ring a stretch of surface that is itself inside out, and no winding fits those.
    # They are never drawn, so a fill must clearly agree with the surface around it to stay.
    is_fill = np.arange(len(faces)) >= surface_count
    faces = faces[~(is_fill & (surface_stats(vertices, faces)[2] < MIN_FILL_FACING))]
    return remove_inverted_faces(vertices, faces)
