"""Download the official Swift image from Docker Hub without using Docker.

Docker Desktop keeps its images on the C: drive. This script saves the layers inside the
project instead and merges them into one root filesystem tar that `wsl --import` accepts.

Usage: python fetch_swift_image.py <output-dir> [tag]
"""
import hashlib
import json
import subprocess
import sys
import tarfile
from pathlib import Path, PurePosixPath

REGISTRY = "https://registry-1.docker.io/v2/library/swift"
TOKEN_URL = "https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/swift:pull"
MANIFEST_TYPES = ", ".join(
    [
        "application/vnd.oci.image.index.v1+json",
        "application/vnd.docker.distribution.manifest.list.v2+json",
        "application/vnd.oci.image.manifest.v1+json",
        "application/vnd.docker.distribution.manifest.v2+json",
    ]
)
CHUNK = 1 << 20


def curl(url, *extra, token=None, accept=None):
    """Fetch with curl, which verifies certificates against the Windows store.

    curl does not forward the Authorization header when a blob redirects to the CDN.
    """
    command = ["curl", "--silent", "--show-error", "--fail", "--location", "--retry", "3"]
    if token:
        command += ["--header", f"Authorization: Bearer {token}"]
    if accept:
        command += ["--header", f"Accept: {accept}"]
    return subprocess.run([*command, *extra, url], check=True, capture_output=True).stdout


def fresh_token():
    return json.loads(curl(TOKEN_URL))["token"]


def file_digest(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(CHUNK), b""):
            digest.update(block)
    return f"sha256:{digest.hexdigest()}"


def download_layer(layer, output_dir):
    target = output_dir / (layer["digest"].split(":")[1] + ".tar.gz")
    if target.exists() and file_digest(target) == layer["digest"]:
        print(f"cached   {target.name[:12]}", flush=True)
        return target
    print(f"download {target.name[:12]} {layer['size'] / 1e6:.0f} MB", flush=True)
    curl(f"{REGISTRY}/blobs/{layer['digest']}", "--output", str(target), token=fresh_token())
    if file_digest(target) != layer["digest"]:
        raise SystemExit(f"checksum mismatch for {target.name}")
    return target


def normalize(name):
    return str(PurePosixPath(name.lstrip("./") or "."))


def merge_layers(layer_paths, rootfs_path):
    """Flatten the layers, honoring OCI whiteout files, into one tar."""
    winner = {}
    for index, layer_path in enumerate(layer_paths):
        print(f"scanning layer {index + 1}/{len(layer_paths)}", flush=True)
        with tarfile.open(layer_path, "r:gz") as layer:
            for member in layer:
                path = PurePosixPath(normalize(member.name))
                if path.name == ".wh..wh..opq":
                    prefix = f"{path.parent}/"
                    for known in [k for k, v in winner.items() if k.startswith(prefix) and v < index]:
                        del winner[known]
                elif path.name.startswith(".wh."):
                    removed = str(path.parent / path.name[4:])
                    for known in [k for k in winner if k == removed or k.startswith(f"{removed}/")]:
                        del winner[known]
                else:
                    winner[str(path)] = index

    with tarfile.open(rootfs_path, "w", format=tarfile.PAX_FORMAT) as rootfs:
        for index, layer_path in enumerate(layer_paths):
            print(f"merging layer {index + 1}/{len(layer_paths)}", flush=True)
            with tarfile.open(layer_path, "r:gz") as layer:
                for member in layer:
                    if winner.get(normalize(member.name)) != index:
                        continue
                    rootfs.addfile(member, layer.extractfile(member) if member.isreg() else None)


def main():
    output_dir = Path(sys.argv[1]).resolve()
    tag = sys.argv[2] if len(sys.argv) > 2 else "6.1"
    output_dir.mkdir(parents=True, exist_ok=True)

    manifest = json.loads(curl(f"{REGISTRY}/manifests/{tag}", token=fresh_token(), accept=MANIFEST_TYPES))
    if "manifests" in manifest:
        chosen = next(
            entry
            for entry in manifest["manifests"]
            if entry["platform"]["os"] == "linux" and entry["platform"]["architecture"] == "amd64"
        )
        url = f"{REGISTRY}/manifests/{chosen['digest']}"
        manifest = json.loads(curl(url, token=fresh_token(), accept=MANIFEST_TYPES))

    config = json.loads(curl(f"{REGISTRY}/blobs/{manifest['config']['digest']}", token=fresh_token()))
    (output_dir / "image-env.txt").write_text("\n".join(config["config"].get("Env", [])) + "\n")

    layer_paths = [download_layer(layer, output_dir) for layer in manifest["layers"]]
    merge_layers(layer_paths, output_dir / "rootfs.tar")
    print(f"done: {output_dir / 'rootfs.tar'}")


if __name__ == "__main__":
    main()
