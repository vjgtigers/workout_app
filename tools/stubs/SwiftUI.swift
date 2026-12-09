// Stand-in for SwiftUI, only good for type-checking this app on Linux.
@_exported import Foundation
@_exported import Observation
@_exported import UIKit

// MARK: - Core

@MainActor @preconcurrency public protocol View {
    associatedtype Body: View
    @ViewBuilder var body: Body { get }
}
extension Never: View { public var body: Never { fatalError() } }
/// What every stub modifier returns.
public struct V: View { public init() {}; public var body: Never { fatalError() } }
public struct EmptyView: View { public init() {}; public var body: Never { fatalError() } }
public struct TupleView<T>: View { public var body: Never { fatalError() } }
public struct Conditional<A, B>: View { public var body: Never { fatalError() } }
extension Optional: View where Wrapped: View { public var body: Never { fatalError() } }

@resultBuilder public struct ViewBuilder {
    public static func buildExpression<C: View>(_ view: C) -> C { view }
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C: View>(_ view: C) -> C { view }
    public static func buildBlock<each C: View>(_ view: repeat each C) -> TupleView<(repeat each C)> { fatalError() }
    public static func buildIf<C: View>(_ view: C?) -> C? { view }
    public static func buildOptional<C: View>(_ view: C?) -> C? { view }
    public static func buildEither<A: View, B: View>(first: A) -> Conditional<A, B> { fatalError() }
    public static func buildEither<A: View, B: View>(second: B) -> Conditional<A, B> { fatalError() }
}

// MARK: - State

@propertyWrapper @dynamicMemberLookup public struct Binding<Value> {
    let get: () -> Value
    let set: (Value) -> Void
    public init(get: @escaping () -> Value, set: @escaping (Value) -> Void) { self.get = get; self.set = set }
    public var wrappedValue: Value { get { get() } nonmutating set { set(newValue) } }
    public var projectedValue: Binding<Value> { self }
    public init(projectedValue: Binding<Value>) { self = projectedValue }
    public subscript<T>(dynamicMember path: WritableKeyPath<Value, T>) -> Binding<T> { fatalError() }
}
@propertyWrapper public struct State<Value> {
    public init(wrappedValue: Value) {}
    public init(initialValue: Value) {}
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding<Value> { fatalError() }
}
extension State where Value: ExpressibleByNilLiteral { public init() { self.init(wrappedValue: nil) } }
@propertyWrapper public struct FocusState<Value> {
    public struct Binding {}
    public var wrappedValue: Value { get { fatalError() } nonmutating set {} }
    public var projectedValue: Binding { Binding() }
    public init() {}
}
@MainActor public struct DismissAction { public func callAsFunction() {} }
public struct EnvironmentValues { public var dismiss: DismissAction { fatalError() } }
@MainActor @propertyWrapper public struct Environment<Value> {
    public init(_ path: KeyPath<EnvironmentValues, Value>) {}
    public init(_ type: Value.Type) where Value: AnyObject & Observable {}
    public var wrappedValue: Value { fatalError() }
}
@propertyWrapper @dynamicMemberLookup public struct Bindable<Value: AnyObject> {
    public var wrappedValue: Value
    public init(wrappedValue: Value) { self.wrappedValue = wrappedValue }
    public var projectedValue: Bindable<Value> { self }
    public subscript<T>(dynamicMember path: ReferenceWritableKeyPath<Value, T>) -> SwiftUI.Binding<T> { fatalError() }
}

extension MutableCollection where Self: RangeReplaceableCollection {
    public mutating func move(fromOffsets: IndexSet, toOffset: Int) {}
    public mutating func remove(atOffsets: IndexSet) {}
}

// MARK: - Styles and values

public struct LocalizedStringKey: ExpressibleByStringInterpolation {
    public init(stringLiteral value: String) {}
}
public protocol ShapeStyle: Sendable {}
public struct Color: ShapeStyle, View, Equatable {
    public init(_ color: UIColor) {}
    init() {}
    public var body: Never { fatalError() }
    public static let accentColor = Color(), primary = Color(), secondary = Color(), green = Color(), teal = Color()
    public func opacity(_ amount: Double) -> Color { self }
}
public struct Material: ShapeStyle {}
extension ShapeStyle where Self == Color {
    public static var secondary: Color { .secondary }
    public static var green: Color { .green }
    public static var primary: Color { .primary }
}
extension ShapeStyle where Self == Material {
    public static var regularMaterial: Material { Material() }
    public static var bar: Material { Material() }
}
public struct Font: Sendable {
    public enum Weight { case semibold, bold, regular }
    public static let largeTitle = Font(), title = Font(), title2 = Font(), title3 = Font()
    public static let headline = Font(), subheadline = Font(), footnote = Font(), caption = Font()
    public func weight(_ weight: Weight) -> Font { self }
    public func bold() -> Font { self }
    public func monospacedDigit() -> Font { self }
}
public protocol Shape: View {}
public struct RoundedRectangle: Shape { public init(cornerRadius: CGFloat) {}; public var body: Never { fatalError() } }
public struct Rectangle: Shape { public init() {}; public var body: Never { fatalError() } }

public enum Edge { case top, bottom, leading, trailing
    public struct Set: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
        public static let all = Set(rawValue: 1), horizontal = Set(rawValue: 2), vertical = Set(rawValue: 4), bottom = Set(rawValue: 8), top = Set(rawValue: 16) } }
public enum VerticalEdge { case top, bottom }
public enum HorizontalAlignment { case leading, center, trailing }
public enum VerticalAlignment { case top, center, bottom }
public struct Alignment { public static let leading = Alignment(), center = Alignment(), top = Alignment(), topLeading = Alignment() }
public enum TextAlignment { case leading, center, trailing }
public enum Axis { case horizontal, vertical
    public struct Set: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
        public static let horizontal = Set(rawValue: 1), vertical = Set(rawValue: 2) } }
public enum Visibility { case automatic, visible, hidden }
public struct PinnedScrollableViews: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
    public static let sectionHeaders = PinnedScrollableViews(rawValue: 1) }
public struct UnitPoint { public static let top = UnitPoint() }
public struct ButtonRole { public static let destructive = ButtonRole(), cancel = ButtonRole() }
public struct ButtonStyleChoice { public static let bordered = ButtonStyleChoice(), borderedProminent = ButtonStyleChoice(), plain = ButtonStyleChoice(), borderless = ButtonStyleChoice() }
public struct ButtonBorderShape { public static let capsule = ButtonBorderShape() }
public struct LabelStyleChoice { public static let iconOnly = LabelStyleChoice() }
public struct PickerStyleChoice { public static let segmented = PickerStyleChoice(), menu = PickerStyleChoice() }
public struct ToggleStyleChoice { public static let button = ToggleStyleChoice() }
public struct TextFieldStyleChoice { public static let roundedBorder = TextFieldStyleChoice() }
public struct ScrollDismissChoice { public static let interactively = ScrollDismissChoice() }
public enum TitleDisplayMode { case inline, large, automatic }
public struct AccessibilityTraits: ExpressibleByArrayLiteral { public init(arrayLiteral: AccessibilityTraits...) {}; public init() {}
    public static let isSelected = AccessibilityTraits() }

// MARK: - Modifiers

@MainActor public protocol ViewModifier {
    associatedtype Body: View
    typealias Content = V
    @ViewBuilder func body(content: Content) -> Body
}

public protocol ToolbarContent {}
public struct ToolbarStub: ToolbarContent {}
@resultBuilder public struct ToolbarContentBuilder {
    public static func buildBlock<C: ToolbarContent>(_ item: C) -> C { item }
    public static func buildBlock<each C: ToolbarContent>(_ item: repeat each C) -> ToolbarStub { ToolbarStub() }
}
public enum ToolbarItemPlacement { case topBarLeading, topBarTrailing, keyboard, cancellationAction, confirmationAction }
public struct ToolbarItem<C: View>: ToolbarContent { public init(placement: ToolbarItemPlacement, @ViewBuilder content: () -> C) {} }
public struct ToolbarItemGroup<C: View>: ToolbarContent { public init(placement: ToolbarItemPlacement, @ViewBuilder content: () -> C) {} }

extension View {
    public func padding(_ edges: Edge.Set = .all, _ length: CGFloat? = nil) -> V { V() }
    public func padding(_ length: CGFloat) -> V { V() }
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> V { V() }
    public func frame(minWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> V { V() }
    public func font(_ font: Font?) -> V { V() }
    public func foregroundStyle<S: ShapeStyle>(_ style: S) -> V { V() }
    public func background<S: ShapeStyle, T: Shape>(_ style: S, in shape: T) -> V { V() }
    public func background<S: ShapeStyle>(_ style: S) -> V { V() }
    public func tint(_ color: Color?) -> V { V() }
    public func lineLimit(_ count: Int?) -> V { V() }
    public func strikethrough(_ active: Bool = true) -> V { V() }
    public func disabled(_ disabled: Bool) -> V { V() }
    public func buttonStyle(_ style: ButtonStyleChoice) -> V { V() }
    public func buttonBorderShape(_ shape: ButtonBorderShape) -> V { V() }
    public func labelStyle(_ style: LabelStyleChoice) -> V { V() }
    public func pickerStyle(_ style: PickerStyleChoice) -> V { V() }
    public func toggleStyle(_ style: ToggleStyleChoice) -> V { V() }
    public func textFieldStyle(_ style: TextFieldStyleChoice) -> V { V() }
    public func keyboardType(_ type: UIKeyboardType) -> V { V() }
    public func focused(_ binding: FocusState<Bool>.Binding) -> V { V() }
    public func multilineTextAlignment(_ alignment: TextAlignment) -> V { V() }
    public func onAppear(perform action: (() -> Void)? = nil) -> V { V() }
    public func onChange<T: Equatable>(of value: T, initial: Bool = false, _ action: @escaping (T, T) -> Void) -> V { V() }
    public func onChange<T: Equatable>(of value: T, initial: Bool = false, _ action: @escaping () -> Void) -> V { V() }
    public func task(_ action: @escaping @Sendable @isolated(any) () async -> Void) -> V { V() }
    public func task<T: Equatable>(id value: T, _ action: @escaping @Sendable @isolated(any) () async -> Void) -> V { V() }
    public func navigationTitle(_ title: LocalizedStringKey) -> V { V() }
    @_disfavoredOverload public func navigationTitle<S: StringProtocol>(_ title: S) -> V { V() }
    public func navigationBarTitleDisplayMode(_ mode: TitleDisplayMode) -> V { V() }
    public func toolbar<C: View>(@ViewBuilder content: () -> C) -> V { V() }
    public func toolbar<C: ToolbarContent>(@ToolbarContentBuilder content: () -> C) -> V { V() }
    public func sheet<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> V { V() }
    public func sheet<I: Identifiable, C: View>(item: Binding<I?>, @ViewBuilder content: @escaping (I) -> C) -> V { V() }
    public func fullScreenCover<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> V { V() }
    public func alert<A: View, M: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> V { V() }
    public func confirmationDialog<A: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> V { V() }
    public func confirmationDialog<A: View, M: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> V { V() }
    public func confirmationDialog<T, A: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?, @ViewBuilder actions: (T) -> A) -> V { V() }
    public func confirmationDialog<T, A: View, M: View>(_ title: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?, @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M) -> V { V() }
    public func safeAreaInset<C: View>(edge: VerticalEdge, @ViewBuilder content: () -> C) -> V { V() }
    public func contentShape<S: Shape>(_ shape: S) -> V { V() }
    public func accessibilityLabel(_ label: LocalizedStringKey) -> V { V() }
    @_disfavoredOverload public func accessibilityLabel<S: StringProtocol>(_ label: S) -> V { V() }
    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> V { V() }
    public func swipeActions<C: View>(@ViewBuilder content: () -> C) -> V { V() }
    public func searchable(text: Binding<String>) -> V { V() }
    public func environment<T: AnyObject & Observable>(_ object: T?) -> V { V() }
    public func tabItem<C: View>(@ViewBuilder _ label: () -> C) -> V { V() }
    public func tag<T: Hashable>(_ tag: T) -> V { V() }
    public func id<T: Hashable>(_ id: T) -> V { V() }
    public func interactiveDismissDisabled(_ disabled: Bool = true) -> V { V() }
    public func scrollDismissesKeyboard(_ mode: ScrollDismissChoice) -> V { V() }
    public func modifier<M: ViewModifier>(_ modifier: M) -> V { V() }
    public func fileImporter(isPresented: Binding<Bool>, allowedContentTypes: [UTType], onCompletion: @escaping (Result<URL, Error>) -> Void) -> V { V() }
}

// MARK: - Containers

public struct NavigationStack<C: View>: View { public init(@ViewBuilder root: () -> C) {}; public var body: Never { fatalError() } }
public struct List<C: View>: View { public init(@ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct Form<C: View>: View { public init(@ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct Group<C: View>: View { public init(@ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct VStack<C: View>: View { public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct HStack<C: View>: View { public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct ZStack<C: View>: View { public init(alignment: Alignment = .center, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct LazyVStack<C: View>: View { public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, pinnedViews: PinnedScrollableViews = [], @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct ScrollView<C: View>: View { public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }
public struct ScrollViewProxy { public func scrollTo<T: Hashable>(_ id: T, anchor: UnitPoint? = nil) {} }
public struct ScrollViewReader<C: View>: View { public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> C) {}; public var body: Never { fatalError() } }
public func withAnimation<R>(_ body: () throws -> R) rethrows -> R { try body() }
public struct TabView<S: Hashable, C: View>: View { public init(selection: Binding<S>, @ViewBuilder content: () -> C) {}; public var body: Never { fatalError() } }

public struct Section<P, C, F>: View { public var body: Never { fatalError() } }
extension Section where P: View, C: View, F: View {
    public init(@ViewBuilder content: () -> C, @ViewBuilder header: () -> P, @ViewBuilder footer: () -> F) { }
}
extension Section where P == EmptyView, C: View, F == EmptyView {
    public init(@ViewBuilder content: () -> C) {}
}
extension Section where P: View, C: View, F == EmptyView {
    public init(@ViewBuilder content: () -> C, @ViewBuilder header: () -> P) {}
}
extension Section where P == EmptyView, C: View, F: View {
    public init(@ViewBuilder content: () -> C, @ViewBuilder footer: () -> F) {}
}
extension Section where P == Text, C: View, F == EmptyView {
    public init(_ title: LocalizedStringKey, @ViewBuilder content: () -> C) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> C) {}
}

public struct ForEach<Data: RandomAccessCollection, ID: Hashable, Content> { }
extension ForEach: View where Content: View {
    public var body: Never { fatalError() }
}
extension ForEach where Content: View, ID == Data.Element.ID, Data.Element: Identifiable {
    public init(_ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content) {}
}
extension ForEach where Content: View {
    public init(_ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content) {}
}
extension ForEach where Content: View {
    public init<C: MutableCollection & RandomAccessCollection>(_ data: Binding<C>, @ViewBuilder content: @escaping (Binding<C.Element>) -> Content)
        where C.Element: Identifiable, ID == C.Element.ID, Data == [C.Element] {}
}
extension ForEach where Content: View {
    public func onMove(perform action: ((IndexSet, Int) -> Void)?) -> ForEach { self }
    public func onDelete(perform action: ((IndexSet) -> Void)?) -> ForEach { self }
}

// MARK: - Views

public struct Text: View {
    public init(_ key: LocalizedStringKey) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ content: S) {}
    public var body: Never { fatalError() }
}
public struct Image: View { public init(systemName: String) {}; public var body: Never { fatalError() } }
public struct Spacer: View { public init() {}; public var body: Never { fatalError() } }
public struct EditButton: View { public init() {}; public var body: Never { fatalError() } }

public struct Label<Title: View, Icon: View>: View { public var body: Never { fatalError() } }
extension Label where Title == Text, Icon == Image {
    public init(_ title: LocalizedStringKey, systemImage: String) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage: String) {}
}
extension Label {
    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {}
}

public struct LabeledContent<L: View, C: View>: View { public var body: Never { fatalError() } }
extension LabeledContent where L == Text, C == Text {
    public init(_ title: LocalizedStringKey, value: String) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, value: String) {}
}
extension LabeledContent where L == Text {
    public init(_ title: LocalizedStringKey, @ViewBuilder content: () -> C) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> C) {}
}
extension LabeledContent {
    public init(@ViewBuilder content: () -> C, @ViewBuilder label: () -> L) {}
}

public struct Button<L: View>: View {
    public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> L) {}
    public var body: Never { fatalError() }
}
extension Button where L == Text {
    public init(_ title: LocalizedStringKey, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void) { self.init(action: action, label: { Text(title) }) }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void) { self.init(action: action, label: { Text(title) }) }
}
extension Button where L == V {
    public init(_ title: LocalizedStringKey, systemImage: String, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void) { self.init(action: action, label: { V() }) }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, systemImage: String, role: ButtonRole? = nil, action: @escaping @MainActor () -> Void) { self.init(action: action, label: { V() }) }
}

public struct Toggle<L: View>: View {
    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> L) {}
    public var body: Never { fatalError() }
}
extension Toggle where L == Text {
    public init(_ title: LocalizedStringKey, isOn: Binding<Bool>) { self.init(isOn: isOn, label: { Text(title) }) }
}
public struct Picker<S: Hashable, C: View>: View {
    public init(_ title: LocalizedStringKey, selection: Binding<S>, @ViewBuilder content: () -> C) {}
    public var body: Never { fatalError() }
}
public struct DatePickerComponents: OptionSet { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
    public static let date = DatePickerComponents(rawValue: 1) }
public struct DatePicker: View {
    public init(_ title: LocalizedStringKey, selection: Binding<Date>, displayedComponents: DatePickerComponents = .date) {}
    public var body: Never { fatalError() }
}
public struct TextField: View {
    public init(_ title: LocalizedStringKey, text: Binding<String>, axis: Axis = .horizontal) {}
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, text: Binding<String>, axis: Axis = .horizontal) {}
    public var body: Never { fatalError() }
}
public struct Stepper: View {
    public init<T: Strideable>(_ title: LocalizedStringKey, value: Binding<T>, in bounds: ClosedRange<T>, step: T.Stride = 1) {}
    public var body: Never { fatalError() }
}
public struct Menu<L: View, C: View>: View {
    public init(@ViewBuilder content: () -> C, @ViewBuilder label: () -> L) {}
    public var body: Never { fatalError() }
}
extension Menu where L == Text {
    public init(_ title: LocalizedStringKey, @ViewBuilder content: () -> C) { self.init(content: content, label: { Text(title) }) }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> C) { self.init(content: content, label: { Text(title) }) }
}
extension Menu where L == V {
    public init(_ title: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> C) { self.init(content: content, label: { V() }) }
}
public struct NavigationLink<L: View, D: View>: View {
    public init(@ViewBuilder destination: () -> D, @ViewBuilder label: () -> L) {}
    public var body: Never { fatalError() }
}
extension NavigationLink where L == Text {
    public init(_ title: LocalizedStringKey, @ViewBuilder destination: () -> D) { self.init(destination: destination, label: { Text(title) }) }
    @_disfavoredOverload public init<S: StringProtocol>(_ title: S, @ViewBuilder destination: () -> D) { self.init(destination: destination, label: { Text(title) }) }
}
public struct Link: View {
    public init(_ title: LocalizedStringKey, destination: URL) {}
    public var body: Never { fatalError() }
}
public struct ShareLink: View {
    public init(_ title: LocalizedStringKey, item: URL) {}
    public var body: Never { fatalError() }
}
public struct ProgressView: View { public init(_ title: LocalizedStringKey) {}; public var body: Never { fatalError() } }
public struct ContentUnavailableView: View {
    public init(_ title: LocalizedStringKey, systemImage: String, description: Text? = nil) {}
    public var body: Never { fatalError() }
}
public struct DisclosureGroup<C: View>: View {
    public init(_ title: LocalizedStringKey, @ViewBuilder content: @escaping () -> C) {}
    public var body: Never { fatalError() }
}
public struct TimelineSchedule { public static func periodic(from: Date, by: TimeInterval) -> TimelineSchedule { TimelineSchedule() } }
public struct TimelineContext { public let date: Date }
public struct TimelineView<C: View>: View {
    public init(_ schedule: TimelineSchedule, @ViewBuilder content: @escaping (TimelineContext) -> C) {}
    public var body: Never { fatalError() }
}

// MARK: - UIKit bridge and app

public struct UIViewRepresentableContext<R: UIViewRepresentable> { public let coordinator: R.Coordinator }
@MainActor @preconcurrency public protocol UIViewRepresentable: View where Body == Never {
    associatedtype UIViewType: UIView
    associatedtype Coordinator = Void
    typealias Context = UIViewRepresentableContext<Self>
    func makeUIView(context: Context) -> UIViewType
    func updateUIView(_ uiView: UIViewType, context: Context)
    func makeCoordinator() -> Coordinator
}
extension UIViewRepresentable { public var body: Never { fatalError() } }

@MainActor public protocol Scene {}
public struct WindowGroup<C: View>: Scene { public init(@ViewBuilder content: @escaping () -> C) {} }
@MainActor public protocol App { associatedtype Body: Scene; var body: Body { get }; init() }
extension App { public static func main() {} }

public struct UTType: Sendable { public static let json = UTType() }
