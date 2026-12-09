"""Select and download the BodyParts3D meshes named in muscle_map.json.

Meshes come from the Kevin-Mattheus-Moerman/BodyParts3D mirror. Every file is checked
against the git blob hash in the saved repository listing before it is used.

Usage: python bodyparts3d.py <data-dir> [--download]
"""
import hashlib
import json
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path, PurePosixPath

REPOSITORY = "Kevin-Mattheus-Moerman/BodyParts3D"
MESH_PREFIX = "assets/BodyParts3D_data/stl/"
MAP_FILE = Path(__file__).with_name("muscle_map.json")


def load_listing(data_dir):
    listing = json.loads((data_dir / "repository_file_listing.json").read_text(encoding="utf-8"))
    return {
        PurePosixPath(entry["path"]).stem: entry
        for entry in listing["tree"]
        if entry["path"].startswith(MESH_PREFIX) and entry["path"].endswith(".stl")
    }


def load_names(data_dir):
    lines = (data_dir / "parts_list_e.txt").read_text(encoding="utf-8").splitlines()[1:]
    return {part.strip('"'): name.strip() for part, _, name in (line.partition("\t") for line in lines)}


def side_of(name):
    match = re.search(r"\b(left|right)\b", name)
    return match.group(1) if match else "center"


def select_parts(data_dir):
    """Return [(muscle, side, part_id, name)] and the mapped names that have no mesh."""
    muscle_map = json.loads(MAP_FILE.read_text(encoding="utf-8"))
    listing = load_listing(data_dir)
    by_base_name = {}
    for part_id, name in load_names(data_dir).items():
        if part_id in listing:
            base = re.sub(r"\b(left|right) ", "", name)
            by_base_name.setdefault(base, []).append((side_of(name), part_id, name))

    selected, missing = [], []
    for muscle, base_names in muscle_map["muscles"].items():
        for base_name in base_names:
            matches = by_base_name.get(base_name)
            if not matches:
                missing.append(f"{muscle}: {base_name}")
                continue
            selected.extend((muscle, side, part_id, name) for side, part_id, name in sorted(matches))
    return selected, missing, muscle_map["skin"]


def blob_hash(content):
    return hashlib.sha1(b"blob %d\x00" % len(content) + content).hexdigest()


def is_valid(path, entry):
    return path.exists() and path.stat().st_size == entry["size"] and blob_hash(path.read_bytes()) == entry["sha"]


def fetch(part_id, entry, mesh_dir):
    target = mesh_dir / f"{part_id}.stl"
    if is_valid(target, entry):
        return False
    url = f"https://raw.githubusercontent.com/{REPOSITORY}/main/{entry['path']}"
    subprocess.run(
        ["curl", "--silent", "--show-error", "--fail", "--location", "--retry", "3", "--output", str(target), url],
        check=True,
    )
    if not is_valid(target, entry):
        target.unlink(missing_ok=True)
        raise RuntimeError(f"{part_id}: content does not match the repository listing")
    return True


def main():
    data_dir = Path(sys.argv[1]).resolve()
    selected, missing, skin_id = select_parts(data_dir)
    listing = load_listing(data_dir)
    part_ids = sorted({part_id for _, _, part_id, _ in selected})
    muscle_bytes = sum(listing[part_id]["size"] for part_id in part_ids)
    print(f"muscle meshes: {len(part_ids)} files, {muscle_bytes / 1e6:.0f} MB")
    print(f"skin mesh: {listing[skin_id]['size'] / 1e6:.0f} MB")
    print("mapped names without a mesh:", missing or "none")

    if "--download" in sys.argv:
        mesh_dir = data_dir / "stl"
        mesh_dir.mkdir(parents=True, exist_ok=True)
        with ThreadPoolExecutor(max_workers=6) as pool:
            jobs = [pool.submit(fetch, part_id, listing[part_id], mesh_dir) for part_id in [*part_ids, skin_id]]
            downloaded = 0
            for number, job in enumerate(jobs, start=1):
                downloaded += job.result()
                if number % 50 == 0:
                    print(f"  checked {number}/{len(jobs)}", flush=True)
        print(f"downloaded {downloaded}, verified {len(jobs)}")


if __name__ == "__main__":
    main()
