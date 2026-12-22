import SwiftUI

@main
struct ScooterDashboardApp: App {
    @StateObject private var scooter = ScooterManager()
    @AppStorage("appearance") private var appearance = "dark"   // "dark" = Schwarz, "light" = Weiß

    var body: some Scene {
        WindowGroup {
            StartView()
                .environmentObject(scooter)
                .preferredColorScheme(appearance == "light" ? .light : .dark)
        }
    }
}
