import SwiftUI

@main
struct GartensteuerungApp: App {
    @StateObject private var bluetooth = BluetoothController()

    var body: some Scene {
        WindowGroup {
            DashboardView()
                .environmentObject(bluetooth)
                .preferredColorScheme(.dark)
        }
    }
}
