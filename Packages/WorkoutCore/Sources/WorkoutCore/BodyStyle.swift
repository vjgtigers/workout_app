/// How each part of the 3D body should be drawn.
public struct BodyStyle: Equatable {
    public enum Appearance: Equatable {
        /// Tapped or picked from a list.
        case selected
        /// Used by what is on screen, from just above 0 to 1.
        case worked(Double)
        /// Nothing is highlighted, so every muscle looks natural.
        case resting
        /// Other muscles are highlighted and this one is not.
        case unused
    }

    /// Opacity of muscles that are faded out of the way in see-through mode.
    public static let fadedOpacity = 0.1

    public var highlight: [Muscle: Double]
    public var selected: Muscle?
    public var isSeeThrough: Bool
    public var showsSkin: Bool

    public init(
        highlight: [Muscle: Double] = [:], selected: Muscle? = nil,
        isSeeThrough: Bool = false, showsSkin: Bool = true
    ) {
        self.highlight = highlight
        self.selected = selected
        self.isSeeThrough = isSeeThrough
        self.showsSkin = showsSkin
    }

    public func appearance(of muscle: Muscle) -> Appearance {
        if muscle == selected { return .selected }
        if let load = highlight[muscle], load > 0 { return .worked(min(load, 1)) }
        return highlight.isEmpty ? .resting : .unused
    }

    /// See-through mode fades everything that is neither worked nor selected.
    public func opacity(of muscle: Muscle) -> Double {
        guard isSeeThrough else { return 1 }
        switch appearance(of: muscle) {
        case .selected, .worked: return 1
        case .resting, .unused: return BodyStyle.fadedOpacity
        }
    }

    /// True when a main muscle is hidden under others, so the user needs to see through them.
    public static func prefersSeeThrough(_ highlight: [Muscle: Double]) -> Bool {
        highlight.contains { $0.key.isDeep && $0.value >= MuscleLoad.primary }
    }

    /// The muscle a tap means, given the muscles under the finger from nearest to farthest.
    /// In see-through mode a worked muscle behind faded ones is the likely target.
    public func tapped(_ hits: [Muscle]) -> Muscle? {
        hits.first { opacity(of: $0) >= 1 } ?? hits.first
    }
}
