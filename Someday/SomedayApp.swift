import SwiftUI

@main
struct SomedayApp: App {
    @State private var store = ScheduleStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
        }
    }
}
