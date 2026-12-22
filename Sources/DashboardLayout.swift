import SwiftUI

// MARK: - Welche Elemente es gibt
enum WidgetKind: String, Codable, CaseIterable, Identifiable {
    case controllerTemp, motorTemp, battery, batteryTemp, voltage, current, power, minimap
    case brake, tripDistance, tripTime, maxSpeed, avgSpeed, range, odometer
    case mode, regen, cruise, taillight

    var id: String { rawValue }

    var title: String {
        switch self {
        case .controllerTemp: return tr("Controller", "Controller")
        case .motorTemp:      return tr("Motor", "Motor")
        case .battery:        return tr("Akku", "Battery")
        case .batteryTemp:    return tr("Akku-Temp.", "Battery temp.")
        case .voltage:        return tr("Spannung", "Voltage")
        case .current:        return tr("Strom", "Current")
        case .power:          return tr("Leistung", "Power")
        case .minimap:        return tr("Minimap", "Minimap")
        case .brake:          return tr("Bremsen", "Braking")
        case .tripDistance:   return tr("Fahrtstrecke", "Trip distance")
        case .tripTime:       return tr("Fahrzeit", "Ride time")
        case .maxSpeed:       return tr("Höchstwert", "Top speed")
        case .avgSpeed:       return tr("Ø Tempo", "Avg. speed")
        case .range:          return tr("Reichweite", "Range")
        case .odometer:       return tr("Gesamt-km", "Odometer")
        case .mode:           return tr("Fahrmodus", "Mode")
        case .regen:          return tr("Rekuperation", "Regen")
        case .cruise:         return tr("Tempomat", "Cruise")
        case .taillight:      return tr("Rücklicht", "Tail light")
        }
    }
}

/// Position und Größe als Anteil (0...1) der Dashboard-Fläche, so passt es auf jedes iPhone.
struct DashWidget: Codable, Identifiable, Equatable {
    var kind: WidgetKind
    var x: Double
    var y: Double
    var w: Double
    var h: Double
    var id: String { kind.rawValue }

    /// Überlappen sich zwei Elemente? (Berühren ist erlaubt.)
    func overlaps(_ o: DashWidget) -> Bool {
        let e = 0.004
        return x < o.x + o.w - e && x + w > o.x + e && y < o.y + o.h - e && y + h > o.y + e
    }
}

final class DashboardLayoutStore: ObservableObject {
    private let key = "dashboardLayout.v3"

    static let defaults: [DashWidget] = [
        DashWidget(kind: .controllerTemp, x: 0.00, y: 0.00, w: 0.31, h: 0.30),
        DashWidget(kind: .motorTemp,      x: 0.33, y: 0.00, w: 0.36, h: 0.30),
        DashWidget(kind: .battery,        x: 0.71, y: 0.00, w: 0.29, h: 0.30),
        DashWidget(kind: .voltage,        x: 0.00, y: 0.32, w: 0.31, h: 0.17),
        DashWidget(kind: .current,        x: 0.33, y: 0.32, w: 0.31, h: 0.17),
        DashWidget(kind: .power,          x: 0.66, y: 0.32, w: 0.34, h: 0.17),
        DashWidget(kind: .minimap,        x: 0.00, y: 0.51, w: 1.00, h: 0.49)
    ]

    @Published var items: [DashWidget] {
        didSet { save() }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: "dashboardLayout.v3"),
           let saved = try? JSONDecoder().decode([DashWidget].self, from: data) {
            items = saved
        } else {
            items = Self.defaults
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    var hidden: [WidgetKind] {
        WidgetKind.allCases.filter { kind in !items.contains { $0.kind == kind } }
    }

    static func defaultSize(_ kind: WidgetKind) -> (w: Double, h: Double) {
        switch kind {
        case .minimap:                     return (1.0, 0.45)
        case .motorTemp:                   return (0.375, 0.30)
        case .controllerTemp, .battery:    return (0.30, 0.30)
        default:                           return (0.30, 0.15)
        }
    }

    /// Sucht die erste freie Stelle, an der ein Element dieser Größe niemanden überdeckt.
    private func freeSpot(w: Double, h: Double) -> (x: Double, y: Double)? {
        for iy in 0...40 {
            let y = Double(iy) * 0.025
            if y + h > 1.0001 { break }
            for ix in 0...40 {
                let x = Double(ix) * 0.025
                if x + w > 1.0001 { break }
                let cand = DashWidget(kind: .voltage, x: x, y: y, w: w, h: h)
                if !items.contains(where: { cand.overlaps($0) }) { return (x, y) }
            }
        }
        return nil
    }

    /// Fügt ein Element an einer freien Stelle ein. Gibt false zurück, wenn kein Platz ist.
    @discardableResult
    func add(_ kind: WidgetKind) -> Bool {
        guard !items.contains(where: { $0.kind == kind }) else { return true }
        var size = Self.defaultSize(kind)
        for _ in 0..<7 {
            if let p = freeSpot(w: size.w, h: size.h) {
                items.append(DashWidget(kind: kind, x: p.x, y: p.y, w: size.w, h: size.h))
                return true
            }
            size.w = max(0.175, ((size.w * 0.85) / 0.025).rounded() * 0.025)
            size.h = max(0.1, ((size.h * 0.85) / 0.025).rounded() * 0.025)
        }
        return false
    }

    func remove(_ kind: WidgetKind) { items.removeAll { $0.kind == kind } }

    func update(_ widget: DashWidget) {
        guard let i = items.firstIndex(where: { $0.kind == widget.kind }) else { return }
        items[i] = widget
    }

    func reset() { items = Self.defaults }
}
