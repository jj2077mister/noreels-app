import SwiftUI

@main
struct NoReelsApp: App {
    init() { NotificationManager.shared.start() }

    var body: some Scene {
        WindowGroup {
            InstagramView()
                .background(Color.black)
        }
    }
}
