import SwiftUI

private func gaugePoint(_ v: Double, _ maxValue: Double, _ r: CGFloat, _ c: CGPoint) -> CGPoint {
    let t = Double.pi - (v / maxValue) * Double.pi
    return CGPoint(x: c.x + r * CGFloat(cos(t)), y: c.y - r * CGFloat(sin(t)))
}

/// Bogen von 0 bis `value`. Der Wert ist animierbar, deshalb bewegt sich der Bogen sanft.
struct GaugeArc: Shape {
    var value: Double
    let maxValue: Double

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.maxY - 13)
        let r = min(rect.width / 2 - 8, rect.height - 26)
        var p = Path()
        p.move(to: gaugePoint(0, maxValue, r, c))
        guard value > 0 else { return p }
        let steps = 70
        for i in 1...steps {
            p.addLine(to: gaugePoint(value * Double(i) / Double(steps), maxValue, r, c))
        }
        return p
    }
}

/// Die Nadel, ebenfalls sanft animierbar.
struct GaugeNeedle: Shape {
    var value: Double
    let maxValue: Double

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.maxY - 13)
        let r = min(rect.width / 2 - 8, rect.height - 26)
        var p = Path()
        p.move(to: c)
        p.addLine(to: gaugePoint(value, maxValue, r - 18, c))
        return p
    }
}

/// Halbkreis-Tacho: Striche alle 5, Zahlen alle 10, Nadel + farbiger Fortschrittsbogen.
struct SpeedGauge: View {
    let speed: Double
    let maxValue: Double

    private var clamped: Double { min(max(speed, 0), maxValue) }

    var body: some View {
        GeometryReader { geo in
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height - 13)
            let r = min(geo.size.width / 2 - 8, geo.size.height - 26)
            ZStack {
                GaugeArc(value: maxValue, maxValue: maxValue)
                    .stroke(Color.primary.opacity(0.12), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                GaugeArc(value: clamped, maxValue: maxValue)
                    .stroke(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round))

                ForEach(Array(stride(from: 0, through: Int(maxValue), by: 5)), id: \.self) { k in
                    let major = k % 10 == 0
                    Path { p in
                        p.move(to: gaugePoint(Double(k), maxValue, r - (major ? 24 : 18), c))
                        p.addLine(to: gaugePoint(Double(k), maxValue, r - 10, c))
                    }
                    .stroke(major ? Color.primary.opacity(0.9) : Color.secondary.opacity(0.6),
                            style: StrokeStyle(lineWidth: major ? 2.5 : 1.5, lineCap: .round))
                    if major {
                        Text("\(k)").font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .position(gaugePoint(Double(k), maxValue, r - 44, c))
                    }
                }

                GaugeNeedle(value: clamped, maxValue: maxValue)
                    .stroke(Color.primary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                Circle().fill(Color.primary).frame(width: 18, height: 18).position(c)
                Circle().fill(Color(.systemBackground)).frame(width: 7, height: 7).position(c)
            }
            .animation(.easeOut(duration: 0.25), value: speed)
        }
    }
}
