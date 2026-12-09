@_exported import Foundation

public struct Selector { public init() {} }

public struct UIColor: Sendable {
    public init(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {}
    public init(white: CGFloat, alpha: CGFloat) {}
    public static let systemTeal = UIColor(white: 0, alpha: 1)
    public static let clear = UIColor(white: 0, alpha: 1)
    public static let systemGroupedBackground = UIColor(white: 0, alpha: 1)
    public static let secondarySystemGroupedBackground = UIColor(white: 0, alpha: 1)
    public static let secondarySystemBackground = UIColor(white: 0, alpha: 1)
}

@MainActor open class UIResponder: NSObject {
    public func resignFirstResponder() -> Bool { true }
}
open class UIView: UIResponder {
    public override init() {}
    public var backgroundColor: UIColor?
    public var bounds: CGRect = .zero
    public var isAccessibilityElement = false
    public var accessibilityLabel: String?
    public func addGestureRecognizer(_ gesture: UIGestureRecognizer) {}
}
@MainActor open class UIGestureRecognizer: NSObject {
    public init(target: Any?, action: Selector?) {}
    public var view: UIView?
    public func location(in view: UIView?) -> CGPoint { .zero }
    public func require(toFail other: UIGestureRecognizer) {}
}
public final class UIPanGestureRecognizer: UIGestureRecognizer {
    public var minimumNumberOfTouches = 1
    public var maximumNumberOfTouches = 1
    public func translation(in view: UIView?) -> CGPoint { .zero }
    public func setTranslation(_ point: CGPoint, in view: UIView?) {}
}
public final class UIPinchGestureRecognizer: UIGestureRecognizer { public var scale: CGFloat = 1 }
public final class UITapGestureRecognizer: UIGestureRecognizer { public var numberOfTapsRequired = 1 }

@MainActor public final class UIApplication: UIResponder {
    public static let shared = UIApplication()
    @discardableResult
    public func sendAction(_ action: Selector, to target: Any?, from sender: Any?, for event: Any?) -> Bool { true }
}
@MainActor public final class UINotificationFeedbackGenerator {
    public enum FeedbackType { case success, warning, error }
    public init() {}
    public func notificationOccurred(_ type: FeedbackType) {}
}
public enum UIKeyboardType { case decimalPad, numberPad, `default` }

extension URL {
    public static var applicationSupportDirectory: URL { URL(fileURLWithPath: "/") }
    public func startAccessingSecurityScopedResource() -> Bool { true }
    public func stopAccessingSecurityScopedResource() {}
}
