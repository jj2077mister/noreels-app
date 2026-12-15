import SwiftUI
import AVFoundation

@main
struct NoTubeApp: App {
    init() {
        // Ήχος ακόμα και με τον διακόπτη σίγασης, και συνέχεια στο παρασκήνιο.
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback)
        try? session.setActive(true)
    }

    var body: some Scene {
        WindowGroup {
            YouTubeView()
                .background(Color.black)
        }
    }
}
