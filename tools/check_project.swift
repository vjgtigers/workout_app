// Checks that the hand-written Xcode project parses and that its references resolve.
// Usage: swift tools/check_project.swift <repository root>
import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let projectURL = root.appendingPathComponent("WorkoutApp.xcodeproj/project.pbxproj")

func fail(_ message: String) -> Never {
    print("project check failed: \(message)")
    exit(1)
}

var format = PropertyListSerialization.PropertyListFormat.xml
guard let bytes = try? Data(contentsOf: projectURL),
      let project = (try? PropertyListSerialization.propertyList(from: bytes, options: [], format: &format))
        as? [String: Any],
      let objects = project["objects"] as? [String: [String: Any]],
      let rootID = project["rootObject"] as? String
else { fail("could not parse \(projectURL.path)") }

let isObjectID = { (text: String) in text.count == 24 && text.allSatisfy(\.isHexDigit) }

/// Every string that looks like an object id must name an object.
func checkReferences(_ value: Any) {
    switch value {
    case let text as String where isObjectID(text):
        if objects[text] == nil { fail("missing object \(text)") }
    case let list as [Any]:
        list.forEach(checkReferences)
    case let dictionary as [String: Any]:
        dictionary.values.forEach(checkReferences)
    default:
        break
    }
}

checkReferences(rootID)
objects.values.forEach { checkReferences($0) }

for object in objects.values {
    let path: String?
    switch object["isa"] as? String {
    case "PBXFileSystemSynchronizedRootGroup": path = object["path"] as? String
    case "XCLocalSwiftPackageReference": path = object["relativePath"] as? String
    default: path = nil
    }
    if let path, !FileManager.default.fileExists(atPath: root.appendingPathComponent(path).path) {
        fail("missing folder \(path)")
    }
}

print("project file ok: \(objects.count) objects")
