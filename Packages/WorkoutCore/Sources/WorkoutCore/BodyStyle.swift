/// How each part of the 3D body should be drawn.
public struct BodyStyle: Equatable {
    /// What the colors of the worked muscles stand for.
    public enum Meaning: Equatable {
        /// Red for a main muscle, yellow for a supporting one: what an exercise or workout works.
        case roles
        /// Redder for more sets, yellower for fewer: how much each muscle was trained.
        case weeklySets
        /// Only the muscle picked is marked; the rest are just grey.
        case choice
    }

    /// One color on screen and what it means.
    public struct LegendEntry: Equatable {
        public let appearance: Appearance
        public let label: String
    }

    public enum Appearance: Hashable {
        /// Tapped or picked from a list.
        case selected
        /// Used by what is on screen, from just above 0 to 1.
        case worked(Double)
        /// Nothing is highlighted, so every muscle is drawn plain and neutral.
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
    public var meaning: Meaning

    public init(
        highlight: [Muscle: Double] = [:], selected: Muscle? = nil,
        isSeeThrough: Bool = false, showsSkin: Bool = true, meaning: Meaning = .roles
    ) {
        self.highlight = highlight
        self.selected = selected
        self.isSeeThrough = isSeeThrough
        self.showsSkin = showsSkin
        self.meaning = meaning
    }

    public func appearance(of muscle: Muscle) -> Appearance {
        if muscle == selected { return .selected }
        if let load = highlight[muscle], load > 0 { return .worked(min(load, 1)) }
        return highlight.isEmpty ? .resting : .unused
    }

    /// What each color on the body means. Lists only colors that are drawn right now, so a
    /// workout with no supporting muscles has no "Supporting" entry. Empty when nothing is
    /// highlighted, since every muscle is then drawn plain and neutral.
    public var legend: [LegendEntry] {
        var hasStrong = false, hasLight = false, hasUnused = false, hasSelected = false
        for muscle in Muscle.allCases {
            switch appearance(of: muscle) {
            case .selected: hasSelected = true
            case .worked(let load):
                if load >= MuscleLoad.primary { hasStrong = true } else { hasLight = true }
            case .unused: hasUnused = true
            case .resting: break
            }
        }

        var entries: [LegendEntry] = []
        switch meaning {
        case .roles:
            if hasStrong { entries.append(LegendEntry(appearance: .worked(MuscleLoad.primary), label: "Main muscle")) }
            if hasLight { entries.append(LegendEntry(appearance: .worked(MuscleLoad.secondary), label: "Supporting")) }
            if hasUnused { entries.append(LegendEntry(appearance: .unused, label: "Not used")) }
        case .weeklySets:
            if hasStrong { entries.append(LegendEntry(appearance: .worked(MuscleLoad.primary), label: "Most sets")) }
            if hasLight { entries.append(LegendEntry(appearance: .worked(MuscleLoad.secondary), label: "Fewer sets")) }
            if hasUnused { entries.append(LegendEntry(appearance: .unused, label: "None")) }
        case .choice:
            if hasUnused { entries.append(LegendEntry(appearance: .unused, label: "Other muscles")) }
        }
        if hasSelected { entries.append(LegendEntry(appearance: .selected, label: "Selected")) }
        return entries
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
