import SwiftUI
import WorkoutCore

/// The 3D body with its controls and a card describing the selected muscle.
struct BodyExplorerView: View {
    let highlight: [Muscle: Double]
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
            showsSkin: showsSkin
        )
    }

    var body: some View {
        VStack(spacing: 8) {
            model
                .frame(maxWidth: .infinity, maxHeight: .infinity)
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
