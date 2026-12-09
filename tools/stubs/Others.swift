//== Charts
@_exported import SwiftUI

public protocol ChartContent {}
public struct ChartStub: ChartContent { public init() {} }
@resultBuilder public struct ChartContentBuilder {
    public static func buildBlock<C: ChartContent>(_ content: C) -> C { content }
    public static func buildBlock<each C: ChartContent>(_ content: repeat each C) -> ChartStub { ChartStub() }
    public static func buildExpression<C: ChartContent>(_ content: C) -> ChartStub { ChartStub() }
    public static func buildOptional(_ content: ChartStub?) -> ChartStub { ChartStub() }
}
extension ForEach: ChartContent where Content: ChartContent {}
extension ForEach where Content: ChartContent, ID == Data.Element.ID, Data.Element: Identifiable {
    public init(_ data: Data, @ChartContentBuilder content: @escaping (Data.Element) -> Content) { fatalError() }
}
public struct Chart<C: ChartContent>: View {
    public init(@ChartContentBuilder content: () -> C) {}
    public init<D: RandomAccessCollection, R: ChartContent>(_ data: D, @ChartContentBuilder content: @escaping (D.Element) -> R) where D.Element: Identifiable, C == ForEach<D, D.Element.ID, R> {}
    public var body: Never { fatalError() }
}
public struct PlottableValue {
    public static func value<S: StringProtocol, T>(_ label: S, _ value: T) -> PlottableValue { PlottableValue() }
}
public struct LineMark: ChartContent {
    public init(x: PlottableValue, y: PlottableValue) {}
    public init(x: PlottableValue, y: PlottableValue, series: PlottableValue) {}
}
public struct PointMark: ChartContent { public init(x: PlottableValue, y: PlottableValue) {} }
extension ChartContent { public func foregroundStyle(by value: PlottableValue) -> ChartStub { ChartStub() } }
public struct ScaleDomain { public static func automatic(includesZero: Bool) -> ScaleDomain { ScaleDomain() } }
extension View { public func chartYScale(domain: ScaleDomain) -> V { V() } }
//== SceneKit
@_exported import UIKit

public struct SCNVector3 {
    public var x: Float, y: Float, z: Float
    public init(_ x: Float, _ y: Float, _ z: Float) { self.x = x; self.y = y; self.z = z }
}
public class SCNScene: NSObject { public let rootNode = SCNNode() }
public class SCNNode: NSObject {
    public override init() {}
    public init(geometry: SCNGeometry?) {}
    public var name: String?
    public var geometry: SCNGeometry?
    public var position = SCNVector3(0, 0, 0)
    public var eulerAngles = SCNVector3(0, 0, 0)
    public var renderingOrder = 0
    public var isHidden = false
    public var camera: SCNCamera?
    public var light: SCNLight?
    public func addChildNode(_ node: SCNNode) {}
}
public class SCNMaterialProperty { public var contents: Any? }
public class SCNMaterial: NSObject {
    public enum LightingModel { case lambert, blinn, constant }
    public var lightingModel = LightingModel.lambert
    public var isDoubleSided = false
    public let diffuse = SCNMaterialProperty()
    public var transparency: CGFloat = 1
    public var writesToDepthBuffer = true
}
public class SCNGeometrySource: NSObject {
    public override init() {}
    public convenience init(vertices: [SCNVector3]) { self.init() }
    public convenience init(normals: [SCNVector3]) { self.init() }
}
public enum SCNGeometryPrimitiveType { case triangles }
public class SCNGeometryElement: NSObject {
    public override init() {}
    public convenience init<I: FixedWidthInteger>(indices: [I], primitiveType: SCNGeometryPrimitiveType) { self.init() }
}
public class SCNGeometry: NSObject {
    public override init() {}
    public convenience init(sources: [SCNGeometrySource], elements: [SCNGeometryElement]?) { self.init() }
    public var materials: [SCNMaterial] = []
    public var firstMaterial: SCNMaterial?
    public override func copy() -> Any { self }
}
public class SCNCamera: NSObject {
    public var usesOrthographicProjection = false
    public var orthographicScale: Double = 1
    public var zNear: Double = 0
    public var zFar: Double = 0
}
public class SCNLight: NSObject {
    public enum LightType { case ambient, directional }
    public var type = LightType.ambient
    public var intensity: CGFloat = 0
}
public enum SCNAntialiasingMode { case none, multisampling4X }
public struct SCNHitTestOption: Hashable { public static let searchMode = SCNHitTestOption() }
public enum SCNHitTestSearchMode: Int { case closest, all, any }
public struct SCNHitTestResult { public let node: SCNNode }
public class SCNView: UIView {
    public var scene: SCNScene?
    public var pointOfView: SCNNode?
    public var antialiasingMode = SCNAntialiasingMode.none
    public func hitTest(_ point: CGPoint, options: [SCNHitTestOption: Any]?) -> [SCNHitTestResult] { [] }
}
//== UserNotifications
@_exported import Foundation

public struct UNAuthorizationOptions: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
    public static let alert = UNAuthorizationOptions(rawValue: 1), sound = UNAuthorizationOptions(rawValue: 2) }
public final class UNUserNotificationCenter: @unchecked Sendable {
    public static func current() -> UNUserNotificationCenter { UNUserNotificationCenter() }
    public func removePendingNotificationRequests(withIdentifiers: [String]) {}
    public func requestAuthorization(options: UNAuthorizationOptions, completionHandler: @escaping @Sendable (Bool, Error?) -> Void) {}
    public func add(_ request: UNNotificationRequest) {}
}
public struct UNNotificationSound { public static let `default` = UNNotificationSound() }
public final class UNMutableNotificationContent { public init() {}; public var title = ""; public var body = ""; public var sound: UNNotificationSound? }
public final class UNTimeIntervalNotificationTrigger { public init(timeInterval: TimeInterval, repeats: Bool) {} }
public final class UNNotificationRequest { public init(identifier: String, content: UNMutableNotificationContent, trigger: UNTimeIntervalNotificationTrigger?) {} }
//== UniformTypeIdentifiers
@_exported import SwiftUI
