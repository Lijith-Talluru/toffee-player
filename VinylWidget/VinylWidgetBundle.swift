import SwiftUI
import WidgetKit

@main
struct VinylWidgetBundle: WidgetBundle {
    var body: some Widget {
        VinylNowPlayingWidget()
        VinylControlCenterWidget()
        ToffeePlaybackLiveActivity()
    }
}
