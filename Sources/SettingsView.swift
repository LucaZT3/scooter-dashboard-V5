import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var scooter: ScooterManager

    @AppStorage("language") private var language = "de"
    @AppStorage("appearance") private var appearance = "dark"
    @AppStorage("useMph") private var useMph = false
    @AppStorage("useFahrenheit") private var useF = false
    @AppStorage("speedStyle") private var speedStyle = "gauge"
    @AppStorage("gaugeMax") private var gaugeMax = 70.0
    @AppStorage("powerMax") private var powerMax = 800.0
    @AppStorage("showSideBars") private var showSideBars = true
    @AppStorage("warnTemp") private var warnTemp = 120.0
    @AppStorage("batteryWarn") private var batteryWarn = 15.0
    @AppStorage("haptics") private var haptics = true
    @AppStorage("mapDistance") private var mapDistance = 300.0
    @AppStorage("mapFollowsHeading") private var mapFollowsHeading = true
    @AppStorage("keepAwake") private var keepAwake = true

    var body: some View {
        NavigationStack {
            Form {
                Section(tr("Sprache", "Language")) {
                    Picker(tr("Sprache", "Language"), selection: $language) {
                        Text("Deutsch").tag("de")
                        Text("English").tag("en")
                    }
                    .pickerStyle(.segmented)
                }

                Section(tr("Darstellung", "Appearance")) {
                    Picker(tr("Darstellung", "Appearance"), selection: $appearance) {
                        Text(tr("Schwarz", "Black")).tag("dark")
                        Text(tr("Weiß", "White")).tag("light")
                    }
                    .pickerStyle(.segmented)
                }

                Section(tr("Einheiten", "Units")) {
                    Picker(tr("Tempo", "Speed"), selection: $useMph) {
                        Text("km/h").tag(false)
                        Text("mph").tag(true)
                    }
                    .pickerStyle(.segmented)
                    Picker(tr("Temperatur", "Temperature"), selection: $useF) {
                        Text("°C").tag(false)
                        Text("°F").tag(true)
                    }
                    .pickerStyle(.segmented)
                }

                Section(tr("Tacho", "Gauge")) {
                    Picker(tr("Anzeige", "Display"), selection: $speedStyle) {
                        Text(tr("Digital", "Digital")).tag("digital")
                        Text(tr("Tacho", "Gauge")).tag("gauge")
                    }
                    .pickerStyle(.segmented)
                    Stepper(tr("Maximum: \(Int(gaugeMax)) km/h", "Maximum: \(Int(gaugeMax)) km/h"),
                            value: $gaugeMax, in: 40...100, step: 10)
                    Toggle(tr("Seitenbalken (Akku und Leistung)", "Side bars (battery and power)"), isOn: $showSideBars)
                    Stepper(tr("Leistungs-Maximum: \(Int(powerMax)) W", "Power maximum: \(Int(powerMax)) W"),
                            value: $powerMax, in: 300...2000, step: 100)
                }

                Section(tr("Warnungen", "Warnings")) {
                    Stepper(tr("Motor-Warnung ab \(tempString(warnTemp, f: useF))",
                               "Motor warning at \(tempString(warnTemp, f: useF))"),
                            value: $warnTemp, in: 80...150, step: 5)
                    Stepper(tr("Akku-Warnung bei \(Int(batteryWarn)) %",
                               "Battery warning at \(Int(batteryWarn)) %"),
                            value: $batteryWarn, in: 5...50, step: 5)
                    Toggle(tr("Vibration bei Warnung", "Vibrate on warning"), isOn: $haptics)
                }

                Section(tr("Minimap", "Minimap")) {
                    Stepper(tr("Zoom: \(Int(mapDistance)) m", "Zoom: \(Int(mapDistance)) m"),
                            value: $mapDistance, in: 100...1000, step: 50)
                    Toggle(tr("Karte dreht sich mit", "Map rotates with heading"), isOn: $mapFollowsHeading)
                }

                Section(tr("Allgemein", "General")) {
                    Toggle(tr("Display bleibt an", "Keep screen on"), isOn: $keepAwake)
                    Button(tr("Fahrtdaten zurücksetzen", "Reset trip data")) { scooter.resetTrip() }
                }
            }
            .navigationTitle(tr("Einstellungen", "Settings"))
            .navigationBarTitleDisplayMode(.large)
            .toolbar { Button(tr("Fertig", "Done")) { dismiss() }.fontWeight(.semibold) }
        }
    }
}
