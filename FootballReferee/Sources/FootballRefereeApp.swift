import SwiftUI

@main
struct FootballRefereeApp: App {
    @StateObject private var state = MatchState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
        }
    }
}