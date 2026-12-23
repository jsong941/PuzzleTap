import Combine
import SwiftUI

@main
struct PuzzleTapApp: App {
    init() {
        NSUbiquitousKeyValueStore.default.synchronize()
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
                .preferredColorScheme(.dark)
                .onReceive(NotificationCenter.default
                    .publisher(for: NSUbiquitousKeyValueStore.didChangeExternallyNotification)
                    .receive(on: DispatchQueue.main)) { _ in
                    DailyChallengeStore.shared.mergeCloud()
                    StatsStore.shared.mergeCloud()
                }
        }
    }
}
