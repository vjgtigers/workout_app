import SwiftUI
import WorkoutCore

/// The list of workouts to choose from: saved stacks first, then one row for each kind of block,
/// which opens a page of the blocks of that kind.
struct LibraryView: View {
    @Environment(WorkoutStore.self) private var store

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        WorkoutBuilderView()
                    } label: {
                        Label("Stack a workout", systemImage: "square.stack.3d.up.fill")
                    }
                }
                Section("Saved workouts") {
                    if store.data.routines.isEmpty {
                        Text("Stack blocks and save them to see them here.").foregroundStyle(.secondary)
                    }
                    ForEach(store.data.routines) { routine in
                        NavigationLink {
                            RoutineDetailView(routineID: routine.id)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(routine.name)
                                Text(routine.blocks.compactMap { store.library.block($0.blockID)?.shortName }
                                    .joined(separator: " + "))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                blockKinds
                Section("Programs") {
                    ForEach(Catalog.guides) { guide in
                        NavigationLink(guide.title) { ProgramGuideView(guide: guide) }
                    }
                }
            }
            .navigationTitle("Workouts")
            .activeWorkoutBar()
        }
    }

    /// One row for each kind of block. Custom is always there, since that is where new blocks are made.
    private var blockKinds: some View {
        Section("Blocks") {
            ForEach(Program.allCases) { program in
                let count = store.library.blocks(in: program).count
                if count > 0 || program == .custom {
                    NavigationLink {
                        ProgramBlocksView(program: program)
                    } label: {
                        Label {
                            VStack(alignment: .leading) {
                                Text(program.title)
                                Text(count == 0 ? "None yet" : count == 1 ? "1 block" : "\(count) blocks")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: program.symbol)
                        }
                    }
                }
            }
        }
    }
}

/// Every block of one kind, opened from the Workouts list.
struct ProgramBlocksView: View {
    @Environment(WorkoutStore.self) private var store

    let program: Program

    var body: some View {
        let blocks = store.library.blocks(in: program)
        List {
            Section {
                if blocks.isEmpty {
                    Text("No \(program.title.lowercased()) blocks yet.").foregroundStyle(.secondary)
                }
                ForEach(blocks) { block in
                    NavigationLink {
                        BlockDetailView(blockID: block.id)
                    } label: {
                        BlockRow(block: block)
                    }
                }
            }
            if program == .custom {
                Section {
                    NavigationLink {
                        BlockEditorView()
                    } label: {
                        Label("New block", systemImage: "plus")
                    }
                }
            }
        }
        .navigationTitle("\(program.title) blocks")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension Program {
    var symbol: String {
        switch self {
        case .upperBody: return "figure.strengthtraining.traditional"
        case .forearm: return "hand.raised.fill"
        case .home: return "house.fill"
        case .custom: return "square.and.pencil"
        }
    }
}

struct BlockRow: View {
    let block: WorkoutBlock

    var body: some View {
        VStack(alignment: .leading) {
            Text(block.name)
            Text(block.focus.isEmpty ? "\(block.items.count) exercises" : block.focus)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct ProgramGuideView: View {
    let guide: ProgramGuide

    var body: some View {
        List {
            Section { Text(guide.overview) }
            Section("Progression") {
                ForEach(guide.rules) { rule in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(rule.title).font(.headline)
                        Text(rule.detail).foregroundStyle(.secondary)
                    }
                }
            }
            Section("Recovery") { Text(guide.recovery) }
            if let url = guide.sourceURL.flatMap(URL.init(string:)) {
                Section { Link("Original plan source", destination: url) }
            }
        }
        .navigationTitle(guide.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
