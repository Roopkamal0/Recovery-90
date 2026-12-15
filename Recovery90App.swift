import SwiftUI

@main
struct Recovery90App: App {
    @StateObject private var store = RecoveryStore()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
