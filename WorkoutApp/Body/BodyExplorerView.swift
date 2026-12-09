import SwiftUI
import WorkoutCore

/// The 3D body with its controls and a card describing the selected muscle.
struct BodyExplorerView: View {
    let highlight: [Muscle: Double]
    /// What the highlight colors stand for, which the key under the body spells out.
    var meaning = BodyStyle.Meaning.roles
    @Binding var selected: Muscle?
    /// Extra context for the selected muscle, such as sets this week.
    var detail: @MainActor (Muscle) -> String = { _ in "" }

    @State private var viewpoint = BodyViewpoint()
    @State private var isSeeThrough = false
    @State private var showsSkin = true

    private var style: BodyStyle {
        BodyStyle(
            highlight: highlight, selected: selected,
            // A selected muscle that lies deep would otherwise be invisible.
            isSeeThrough: isSeeThrough || selected?.isDeep == true,
            showsSkin: showsSkin, meaning: meaning
        )
    }

    var body: some View {
        VStack(spacing: 8) {
            model
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            ColorKey(entries: style.legend)
            controls
            if let selected {
                infoCard(selected)
            }
        }
        .task { await BodyModel.shared.load() }
        .onChange(of: highlight, initial: true) { _, newHighlight in
            isSeeThrough = BodyStyle.prefersSeeThrough(newHighlight)
        }
    }

    @ViewBuilder
    private var model: some View {
        if let parts = BodyModel.shared.parts {
            BodySceneView(parts: parts, style: style, viewpoint: viewpoint) { selected = $0 }
        } else if let failure = BodyModel.shared.failure {
            ContentUnavailableView("No body model", systemImage: "exclamationmark.triangle",
                                   description: Text(failure))
        } else {
            ProgressView("Loading body…")
        }
    }

    private var controls: some View {
        HStack {
            ForEach(BodyViewpoint.Side.allCases) { side in
                Button(side.rawValue) {
                    viewpoint = BodyViewpoint(side: side, revision: viewpoint.revision + 1)
                }
            }
            Spacer()
            Toggle("Deep", isOn: $isSeeThrough)
            Toggle("Skin", isOn: $showsSkin)
        }
        .font(.footnote)
        .buttonStyle(.bordered)
        .toggleStyle(.button)
        .padding(.horizontal)
    }

    private func infoCard(_ muscle: Muscle) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(muscle.name).font(.headline)
                // The tapped muscle is drawn teal, so this is where its own role is still shown.
                if meaning == .roles, let load = highlight[muscle], let role = MuscleLoad.roleName(of: load) {
                    HStack(spacing: 6) {
                        ColorDot(color: BodyColors.worked(load))
                        Text(role).font(.footnote.weight(.semibold))
                    }
                }
                Text("\(muscle.region.title)\(muscle.isDeep ? " · deep muscle" : "") · \(muscle.role)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                let extra = detail(muscle)
                if !extra.isEmpty {
                    Text(extra).font(.footnote)
                }
            }
            Spacer()
            Button("Clear selection", systemImage: "xmark.circle.fill") { selected = nil }
                .labelStyle(.iconOnly)
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        .padding(.horizontal)
    }
}

/// A small round swatch of a color used on the body.
struct ColorDot: View {
    let color: UIColor

    var body: some View {
        Circle()
            .fill(Color(color))
            .frame(width: 12, height: 12)
            .overlay(Circle().strokeBorder(.primary.opacity(0.25), lineWidth: 0.5))
    }
}

/// Says what each color on the body means. It lists the colors drawn right now, so it never
/// explains one that is not there.
private struct ColorKey: View {
    let entries: [BodyStyle.LegendEntry]

    var body: some View {
        if !entries.isEmpty {
            HStack(spacing: 14) {
                ForEach(entries, id: \.label) { entry in
                    HStack(spacing: 5) {
                        ColorDot(color: BodyColors.color(for: entry.appearance))
                        Text(entry.label)
                    }
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Colors: " + entries.map(\.label).joined(separator: ", "))
        }
    }
}
