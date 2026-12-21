import SwiftUI

@main
struct UhrAnsageApp: App {
    init() {
        WeatherBackground.register()
    }
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}