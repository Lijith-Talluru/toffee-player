import MediaPlayer
import SwiftUI

/// Wraps Apple's official `MPVolumeView` so Now Playing provides real hardware
/// volume adjustment without custom or fake sliders.
struct SystemVolumeSlider: UIViewRepresentable {
    var tintColor: UIColor

    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        view.showsVolumeSlider = true
        view.tintColor = tintColor
        return view
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {
        uiView.tintColor = tintColor
    }
}
