import SwiftUI

/// Interactive Queue sheet showing Currently Playing and Up Next tracks
/// with tap-to-play, drag-to-reorder, swipe-to-remove, and clear actions.
struct QueueSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: NowPlayingViewModel
    @State private var editMode: EditMode = .inactive

    private var currentIndex: Int {
        viewModel.snapshot.currentQueueIndex ?? 0
    }

    private var upNextItems: [(offset: Int, track: TrackItem)] {
        let items = viewModel.snapshot.queueItems
        guard !items.isEmpty else { return [] }
        let start = min(currentIndex + 1, items.count)
        return (start..<items.count).map { ($0, items[$0]) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.snapshot.queueItems.isEmpty && viewModel.snapshot.currentTrack == nil {
                    emptyQueueState
                } else {
                    List {
                        if let current = viewModel.snapshot.currentTrack {
                            Section("Now Playing") {
                                TrackRowView(
                                    track: current,
                                    isCurrentTrack: true,
                                    isPlaying: viewModel.snapshot.isPlaying,
                                    onTap: {}
                                )
                                .listRowBackground(ToffeeTheme.Colors.background)
                                .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                            }
                        }

                        Section {
                            if upNextItems.isEmpty {
                                Text("No tracks queued up next.")
                                    .font(ToffeeTypography.artistSubtitle)
                                    .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                                    .listRowBackground(ToffeeTheme.Colors.background)
                            } else {
                                ForEach(upNextItems, id: \.offset) { entry in
                                    TrackRowView(
                                        track: entry.track,
                                        isCurrentTrack: false,
                                        isPlaying: false,
                                        onTap: {
                                            viewModel.playQueueItem(at: entry.offset)
                                        }
                                    )
                                    .listRowBackground(ToffeeTheme.Colors.background)
                                    .listRowSeparatorTint(ToffeeTheme.Colors.hairline)
                                }
                                .onDelete { offsets in
                                    let mapped = IndexSet(offsets.map { upNextItems[$0].offset })
                                    viewModel.removeQueueItems(at: mapped)
                                }
                                .onMove { source, destination in
                                    let base = currentIndex + 1
                                    let mappedSource = IndexSet(source.map { base + $0 })
                                    viewModel.moveQueueItem(from: mappedSource, to: base + destination)
                                }
                            }
                        } header: {
                            HStack {
                                Text("Up Next")
                                Spacer()
                                if !upNextItems.isEmpty {
                                    Button("Clear") {
                                        viewModel.clearUpNext()
                                    }
                                    .font(ToffeeTypography.caption)
                                    .foregroundStyle(ToffeeTheme.Colors.accent)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(ToffeeTheme.Colors.background.ignoresSafeArea())
            .environment(\.editMode, $editMode)
            .navigationTitle("Queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !upNextItems.isEmpty {
                        Button(editMode.isEditing ? "Done" : "Edit") {
                            editMode = editMode.isEditing ? .inactive : .active
                        }
                        .foregroundStyle(ToffeeTheme.Colors.accent)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private var emptyQueueState: some View {
        VStack(spacing: ToffeeTheme.Spacing.md) {
            ToffeeRiveMascotView(
                snapshot: .empty,
                context: .emptyState,
                size: 84,
                fallbackStyle: .badge(size: 72)
            )
            Text("Queue is Quiet")
                .font(ToffeeTypography.sectionTitle)
                .foregroundStyle(ToffeeTheme.Colors.primaryText)
            Text("Select any song, album, or playlist to start listening.")
                .font(ToffeeTypography.artistSubtitle)
                .foregroundStyle(ToffeeTheme.Colors.secondaryText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, ToffeeTheme.Spacing.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#if DEBUG
#Preview {
    QueueSheetView(viewModel: NowPlayingViewModel(playbackService: PreviewPlaybackService()))
}
#endif
