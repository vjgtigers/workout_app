"""Run the Swift checks this Windows PC can do, inside the `workout-app-swift` WSL distro.

    python tools/test_core.py          builds and tests Packages/WorkoutCore
    python tools/test_core.py --parse  also syntax-checks the SwiftUI sources (no type checking)
                                       and checks the Xcode project file

On a Mac, use `swift test` inside Packages/WorkoutCore instead.
"""
import io
import subprocess
import sys
import tarfile
from pathlib import Path

DISTRO = "workout-app-swift"
ROOT = Path(__file__).resolve().parent.parent
INCLUDE = [
    "Packages/WorkoutCore", "WorkoutApp", "WorkoutApp.xcodeproj",
    "tools/muscle_map.json", "tools/check_project.swift",
]
SKIP_NAMES = {".build", ".swiftpm", "__pycache__"}


def bundle():
    buffer = io.BytesIO()
    with tarfile.open(fileobj=buffer, mode="w") as archive:
        for relative in INCLUDE:
            if (ROOT / relative).exists():
                archive.add(
                    ROOT / relative, arcname=relative,
                    filter=lambda info: None if Path(info.name).name in SKIP_NAMES else info,
                )
    return buffer.getvalue()


def main():
    script = [
        "set -e",
        # Sources are replaced on every run; the build cache is kept.
        "mkdir -p /work/repo /work/build",
        "rm -rf /work/repo/*",
        "tar -xf - -C /work/repo",
        "cd /work/repo/Packages/WorkoutCore",
        "swift test --scratch-path /work/build 2>&1",
    ]
    if "--parse" in sys.argv:
        script += [
            "cd /work/repo",
            "echo '--- syntax check of app sources'",
            "find WorkoutApp -name '*.swift' | sort | xargs swiftc -parse 2>&1",
            "echo \"parsed $(find WorkoutApp -name '*.swift' | wc -l) app files\"",
            "swift tools/check_project.swift /work/repo 2>&1",
        ]
    result = subprocess.run(
        ["wsl", "-d", DISTRO, "--exec", "sh", "-c", "\n".join(script)], input=bundle()
    )
    sys.exit(result.returncode)


if __name__ == "__main__":
    main()
