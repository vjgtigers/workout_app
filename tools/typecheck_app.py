"""Type-check the SwiftUI app against stand-in Apple modules, inside the WSL Swift distro.

SwiftUI, SceneKit and friends do not exist on Linux, so tools/stubs/ declares just the parts this
app uses, written from memory of Apple's signatures. A pass proves the app's own logic and its calls
into WorkoutCore are consistent; it does NOT prove Xcode accepts the code. Add to a stub when a new
Apple API is used. Run: python tools/typecheck_app.py
"""
import io
import re
import subprocess
import sys
import tarfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def add(archive, name, text):
    data = text.encode("utf-8")
    info = tarfile.TarInfo(name)
    info.size = len(data)
    archive.addfile(info, io.BytesIO(data))


def bundle():
    buffer = io.BytesIO()
    with tarfile.open(fileobj=buffer, mode="w") as archive:
        for stub in ("UIKit", "SwiftUI"):
            add(archive, f"stubs/{stub}.swift", (HERE / "stubs" / f"{stub}.swift").read_text(encoding="utf-8"))
        sections = re.split(r"^//== (\w+)\n", (HERE / "stubs" / "Others.swift").read_text(encoding="utf-8"), flags=re.M)
        for name, text in zip(sections[1::2], sections[2::2]):
            add(archive, f"stubs/{name}.swift", text)
        for path in (ROOT / "Packages/WorkoutCore/Sources/WorkoutCore").glob("*.swift"):
            add(archive, f"core/{path.name}", path.read_text(encoding="utf-8"))
        for path in (ROOT / "WorkoutApp").rglob("*.swift"):
            text = path.read_text(encoding="utf-8")
            # Linux has no Objective-C runtime: drop @objc and replace selectors.
            text = text.replace("@objc ", "")
            text = re.sub(r"#selector\((?:[^()]|\([^()]*\))*\)", "Selector()", text)
            add(archive, f"app/{path.name}", text)
    return buffer.getvalue()


SCRIPT = """
set -e
rm -rf /work/check && mkdir -p /work/check/modules && cd /work/check && tar -xf -
build() {
  swiftc -emit-module -swift-version 5 -module-name $1 -emit-module-path modules/$1.swiftmodule -I modules $2 2>&1
}
build WorkoutCore "core/*.swift"
for name in UIKit SwiftUI Charts SceneKit UserNotifications UniformTypeIdentifiers; do
  build $name stubs/$name.swift
done
swiftc -typecheck -parse-as-library -swift-version 5 -I modules app/*.swift 2>&1
echo TYPECHECK-OK
"""

result = subprocess.run(["wsl", "-d", "workout-app-swift", "--exec", "sh", "-c", SCRIPT], input=bundle())
sys.exit(result.returncode)
