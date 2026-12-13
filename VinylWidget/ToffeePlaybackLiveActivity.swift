import ActivityKit
import AppIntents
import SwiftUI
import UIKit
import WidgetKit

/// ActivityKit Live Activity for Dynamic Island (compact, minimal, expanded)
/// and Lock Screen banner in Toffee Player's matte monochrome aesthetic.
struct ToffeePlaybackLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ToffeePlaybackAttributes.self) { context in
            LockScreenLiveActivityView(state: context.state)
                .activityBackgroundTint(Color(red: 0.067, green: 0.067, blue: 0.067)) // #111111 Matte Black
                .activitySystemActionForegroundColor(Color(red: 0.902, green: 0.831, blue: 0.737))
                .widgetURL(AppGroupConfig.nowPlayingDeepLinkURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    LiveActivityArtworkView(artworkFileName: context.state.artworkFileName, size: 44, cornerRadius: 8)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    HStack(spacing: 6) {
                        Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color(red: 0.902, green: 0.831, blue: 0.737))
                        Image("ToffeeMascot")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 28, height: 28)
                            .clipShape(Circle())
                    }
                }

                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(red: 0.973, green: 0.969, blue: 0.953))
                            .lineLimit(1)
                        Text(context.state.artist)
                            .font(.caption)
                            .foregroundStyle(Color(red: 0.600, green: 0.600, blue: 0.600))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        LiveActivityProgressBar(state: context.state)

                        HStack(spacing: 24) {
                            Button(intent: PreviousTrackIntent()) {
                                Image(systemName: "backward.fill")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color(red: 0.973, green: 0.969, blue: 0.953))
                            }
                            .buttonStyle(.plain)

                            Button(intent: TogglePlayPauseIntent(value: !context.state.isPlaying)) {
                                Image(systemName: context.state.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(Color(red: 0.902, green: 0.831, blue: 0.737))
                            }
                            .buttonStyle(.plain)

                            Button(intent: NextTrackIntent()) {
                                Image(systemName: "forward.fill")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color(red: 0.973, green: 0.969, blue: 0.953))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                LiveActivityArtworkView(artworkFileName: context.state.artworkFileName, size: 22, cornerRadius: 11)
            } compactTrailing: {
                HStack(spacing: 4) {
                    Image("ToffeeMascot")
                        .resizable()
                        .scaledToFill()
                        .frame(width: 20, height: 20)
                        .clipShape(Circle())
                    Image(systemName: context.state.isPlaying ? "waveform" : "pause.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color(red: 0.902, green: 0.831, blue: 0.737))
                }
            } minimal: {
                Image("ToffeeMascot")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 20, height: 20)
                    .clipShape(Circle())
            }
            .widgetURL(AppGroupConfig.nowPlayingDeepLinkURL)
            .keylineTint(Color(red: 0.902, green: 0.831, blue: 0.737))
        }
    }
}

private struct LockScreenLiveActivityView: View {
    let state: ToffeePlaybackAttributes.ContentState

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                LiveActivityArtworkView(artworkFileName: state.artworkFileName, size: 48, cornerRadius: 8)

                VStack(alignment: .leading, spacing: 2) {
                    Text(state.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(red: 0.973, green: 0.969, blue: 0.953))
                        .lineLimit(1)
                    Text(state.artist)
                        .font(.caption)
                        .foregroundStyle(Color(red: 0.600, green: 0.600, blue: 0.600))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                HStack(spacing: 12) {
                    Button(intent: TogglePlayPauseIntent(value: !state.isPlaying)) {
                        Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(red: 0.067, green: 0.067, blue: 0.067))
                            .frame(width: 34, height: 34)
                            .background(Color(red: 0.902, green: 0.831, blue: 0.737), in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button(intent: NextTrackIntent()) {
                        Image(systemName: "forward.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color(red: 0.973, green: 0.969, blue: 0.953))
                            .frame(width: 32, height: 32)
                            .background(Color.white.opacity(0.10), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            LiveActivityProgressBar(state: state)
        }
        .padding(14)
    }
}

private struct LiveActivityProgressBar: View {
    let state: ToffeePlaybackAttributes.ContentState
    private let creamAccent = Color(red: 0.902, green: 0.831, blue: 0.737)

    var body: some View {
        if let interval = state.timerInterval {
            ProgressView(timerInterval: interval, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(creamAccent)
        } else if state.duration > 0 {
            ProgressView(value: min(max(0, state.elapsedAtUpdate), state.duration), total: state.duration)
                .tint(creamAccent)
        }
    }
}

private struct LiveActivityArtworkView: View {
    let artworkFileName: String?
    let size: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        Group {
            if let fileName = artworkFileName,
               let data = SharedNowPlayingStore.shared.loadArtworkData(
                   for: WidgetPlaybackSnapshot(title: "", artist: "", isPlaying: false, artworkFileName: fileName)
               ),
               let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Image("ToffeeMascot")
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}
