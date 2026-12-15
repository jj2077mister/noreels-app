import Foundation
import UserNotifications
import AVFoundation
import UIKit

/// Βγάζει τοπική ειδοποίηση με ήχο όταν αυξάνεται ο αριθμός νέων ειδοποιήσεων του Instagram,
/// και κρατάει το app ζωντανό στο παρασκήνιο παίζοντας αθόρυβο ήχο.
final class NotificationManager {
    static let shared = NotificationManager()

    private var lastCount = -1          // -1 = δεν έχουμε δει ακόμα τιμή (η πρώτη δεν ειδοποιεί)
    private var player: AVAudioPlayer?

    func start() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        startKeepAlive()
    }

    // MARK: - Ειδοποιήσεις

    func handle(unread n: Int) {
        UNUserNotificationCenter.current().setBadgeCount(n) { _ in }
        defer { lastCount = n }
        guard lastCount >= 0, n > lastCount else { return }

        let content = UNMutableNotificationContent()
        content.title = "Instagram"
        let added = n - lastCount
        content.body = added == 1 ? "Έχεις 1 νέα ειδοποίηση" : "Έχεις \(added) νέες ειδοποιήσεις"
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    // MARK: - Να μένει ζωντανό στο παρασκήνιο

    private func startKeepAlive() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification,
                                               object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
            try? AVAudioSession.sharedInstance().setActive(true)
            self?.player?.play()
        }

        player = try? AVAudioPlayer(data: Self.silentWav())
        player?.numberOfLoops = -1
        player?.volume = 0
        player?.prepareToPlay()
        player?.play()
    }

    /// Ένα δευτερόλεπτο σιωπής σε μορφή WAV, φτιαγμένο στη μνήμη.
    private static func silentWav() -> Data {
        let sampleRate = 8000
        let numSamples = sampleRate
        var d = Data()
        func u32(_ v: UInt32) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        d.append("RIFF".data(using: .ascii)!); u32(UInt32(36 + numSamples * 2)); d.append("WAVE".data(using: .ascii)!)
        d.append("fmt ".data(using: .ascii)!); u32(16); u16(1); u16(1)
        u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2)); u16(2); u16(16)
        d.append("data".data(using: .ascii)!); u32(UInt32(numSamples * 2))
        d.append(Data(count: numSamples * 2))
        return d
    }
}
