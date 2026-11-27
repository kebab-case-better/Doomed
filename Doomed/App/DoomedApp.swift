import AVFoundation
import SwiftUI

@main
struct DoomedApp: App {
    @StateObject private var model = AppModel()
    @StateObject private var blocker = AppBlocker()

    init() {
        // "Playback" lets video sound continue with the screen locked or the
        // app in the background, and is required for Picture in Picture.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .environmentObject(blocker)
        }
    }
}
