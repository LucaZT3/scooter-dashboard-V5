import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var scooter: ScooterManager
    @Environment(\.dismiss) private var dismiss
    @StateObject private var layout = DashboardLayoutStore()
    @StateObject private var location = LocationHelper()

    @AppStorage("language") private var language = "de"
    @AppStorage("useMph") private var useMph = false
    @AppStorage("useFahrenheit") private var useF = false
    @AppStorage("warnTemp") private var warnTemp = 120.0
    @AppStorage("batteryWarn") private var batteryWarn = 15.0
    @AppStorage("gaugeMax") private var gaugeMax = 70.0
    @AppStorage("powerMax") private var powerMax = 800.0
    @AppStorage("showSideBars") private var showSideBars = true
    @AppStorage("speedStyle") private var speedStyle = "gauge"      // "gauge" oder "digital"
    @AppStorage("haptics") private var haptics = true
    @AppStorage("keepAwake") private var keepAwake = true

    @State private var showSettings = false
    @State private var blinkOn = false
    @State private var editMode = false
    @State private var selected: WidgetKind?
    @State private var interacting = false
    @State private var toast: String?
    private let blinkTimer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    private var speed: Double { useMph ? scooter.data.speedKmh * 0.621371 : scooter.data.speedKmh }
    private var maxValue: Double { useMph ? (gaugeMax * 0.621371 / 5).rounded() * 5 : gaugeMax }
    private var unit: String { useMph ? "mph" : "km/h" }
    private var motorHot: Bool { (scooter.data.motorTemp ?? 0) >= warnTemp }
    private var lowBattery: Bool { Double(scooter.data.batteryPercent) <= batteryWarn }
    private var batteryColors: [Color] {
        let ok: [Color] = [Color.green, Color.mint]
        let low: [Color] = [Color.red, Color.orange]
        return lowBattery ? low : ok
    }
    private var powerColors: [Color] { [Color.cyan, Color.purple] }

    var body: some View {
        ZStack(alignment: .bottom) {
            AppBackground()

            VStack(spacing: 0) {
                topBar

                GeometryReader { root in
                    let W = root.size.width
                    let H = root.size.height
                    let speedH: CGFloat = speedStyle == "digital" ? 236 : 292
                    let canvasH = max(H - speedH - 26, 240)
                    let total = speedH + canvasH + 26
                    // Im Bearbeitungsmodus wird alles gleichmäßig verkleinert, damit unten das Fenster Platz hat.
                    let editScale = min(1, max(0.55, (H - 136) / max(total, 1)))

                    VStack(spacing: 0) {
                        speedArea
                            .frame(height: speedH)
                        canvas(CGSize(width: W - 32, height: canvasH))
                            .padding(.horizontal, 16)
                            .padding(.top, 8)
                            .padding(.bottom, 18)
                    }
                    .frame(width: W, height: total, alignment: .top)
                    .scaleEffect(editMode ? editScale : 1, anchor: .top)
                    .animation(.spring(response: 0.5, dampingFraction: 0.85), value: editMode)
                    .animation(.spring(response: 0.5, dampingFraction: 0.85), value: speedStyle)
                }
            }

            if editMode {
                EditPanel(layout: layout,
                          onAdd: { kind in
                              var ok = false
                              withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { ok = layout.add(kind) }
                              if ok { selected = kind }
                              else { showToast(tr("Kein Platz frei. Verkleinere oder entferne erst etwas.",
                                                  "No room left. Shrink or remove something first.")) }
                          },
                          onReset: {
                              selected = nil
                              withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { layout.reset() }
                          })
                    .padding(.bottom, 8)
                    .opacity(interacting ? 0.25 : 1)
                    .allowsHitTesting(!interacting)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(.footnote.weight(.medium))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().stroke(Color.primary.opacity(0.15), lineWidth: 1))
                    .padding(.top, 70)
                    .padding(.horizontal, 24)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .onReceive(blinkTimer) { _ in blinkOn.toggle() }
        .onChange(of: motorHot) { _, hot in
            if hot && haptics { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
        }
        .onChange(of: keepAwake) { _, v in UIApplication.shared.isIdleTimerDisabled = v }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = keepAwake
            location.start()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            location.stop()
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
            withAnimation(.easeOut(duration: 0.3)) { if toast == text { toast = nil } }
        }
    }

    // MARK: Obere Leiste
    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                    editMode.toggle()
                    if !editMode { selected = nil; toast = nil }
                }
                if editMode {
                    showToast(tr("Ziehen: verschieben. Ecke ziehen oder zwei Finger: Größe.",
                                 "Drag to move. Drag the corner or pinch to resize."))
                }
            } label: {
                Image(systemName: editMode ? "lock.open.fill" : "lock.fill")
                    .font(.title3.weight(.semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: editMode)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
            }
            .buttonStyle(PressStyle())
            Spacer()
            if editMode {
                Text(tr("Layout bearbeiten", "Edit layout"))
                    .font(.subheadline.weight(.semibold))
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                Spacer()
            }
            circleButton("gearshape.fill") { showSettings = true }
            circleButton("xmark") { scooter.disconnect(); dismiss() }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
    }

    private func circleButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }

    // MARK: Geschwindigkeit mit Balken links (Akku) und rechts (Leistung)
    private var speedArea: some View {
        HStack(spacing: 8) {
            if showSideBars {
                VerticalBar(value: Double(scooter.data.batteryPercent) / 100,
                            icon: "battery.100",
                            label: "\(scooter.data.batteryPercent) %",
                            colors: batteryColors)
                    .frame(width: 46)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
            speedCenter
                .frame(maxWidth: .infinity)
            if showSideBars {
                VerticalBar(value: max(0, scooter.data.powerWatt) / max(powerMax, 1),
                            icon: "bolt.fill",
                            label: String(format: "%.0f W", max(0, scooter.data.powerWatt)),
                            colors: powerColors)
                    .frame(width: 46)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: showSideBars)
    }

    @ViewBuilder
    private var speedCenter: some View {
        if speedStyle == "digital" {
            VStack(spacing: 6) {
                Text("\(Int(speed.rounded()))")
                    .font(.system(size: 150, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.25), value: Int(speed.rounded()))
                    .shadow(color: .blue.opacity(0.35), radius: 18)
                Text(unit).font(.title3.weight(.medium)).foregroundStyle(.secondary)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.12))
                        Capsule()
                            .fill(LinearGradient(colors: [.cyan, .blue, .purple], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, g.size.width * min(max(speed / maxValue, 0), 1)))
                            .animation(.easeOut(duration: 0.25), value: speed)
                    }
                }
                .frame(height: 8)
                .padding(.horizontal, 10)
                .padding(.top, 6)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.94)))
        } else {
            VStack(spacing: 0) {
                SpeedGauge(speed: speed, maxValue: maxValue)
                    .frame(height: 178)
                Text("\(Int(speed.rounded()))")
                    .font(.system(size: 84, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.25), value: Int(speed.rounded()))
                Text(unit).font(.title3.weight(.medium)).foregroundStyle(.secondary)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.94)))
        }
    }

    // MARK: Freie Fläche mit den Elementen
    private func canvas(_ size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.items) { item in
                EditableWidget(
                    item: item,
                    others: layout.items.filter { $0.kind != item.kind },
                    canvas: size,
                    editing: editMode,
                    selected: selected == item.kind,
                    onSelect: { if selected != item.kind { selected = item.kind } },
                    onRemove: {
                        if selected == item.kind { selected = nil }
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { layout.remove(item.kind) }
                    },
                    onCommit: { layout.update($0) },
                    onInteract: { interacting = $0 },
                    onBlocked: {
                        UINotificationFeedbackGenerator().notificationOccurred(.error)
                        showToast(tr("Hier ist schon etwas. Elemente dürfen sich nicht überlappen.",
                                     "Something is already there. Items can’t overlap."))
                    },
                    content: AnyView(widgetContent(item.kind))
                )
                .zIndex(selected == item.kind ? 1 : 0)
                .transition(.scale(scale: 0.85).combined(with: .opacity))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .coordinateSpace(name: "dashCanvas")
    }

    @ViewBuilder
    private func widgetContent(_ kind: WidgetKind) -> some View {
        let d = scooter.data
        let t = scooter.trip
        switch kind {
        case .controllerTemp:
            StatTile(title: kind.title, value: tempString(d.controllerTemp, f: useF))
        case .motorTemp:
            MotorTile(title: kind.title, temp: d.motorTemp, warnAt: warnTemp, blinkOn: blinkOn, useF: useF)
        case .battery:
            StatTile(title: kind.title, value: "\(d.batteryPercent) %", sub: tempString(d.batteryTemp, f: useF),
                     tint: lowBattery ? .red : nil)
        case .batteryTemp:
            StatTile(title: kind.title, value: tempString(d.batteryTemp, f: useF))
        case .voltage:
            StatTile(title: kind.title, value: String(format: "%.1f V", d.voltage))
        case .current:
            StatTile(title: kind.title, value: String(format: "%.1f A", d.current))
        case .power:
            StatTile(title: kind.title, value: String(format: "%.0f W", d.powerWatt))
        case .brake:
            BrakeTile(title: kind.title, decel: t.brakeDecel)
        case .tripDistance:
            StatTile(title: kind.title, value: distance(t.distanceKm))
        case .tripTime:
            StatTile(title: kind.title, value: clock(t.movingSeconds))
        case .maxSpeed:
            StatTile(title: kind.title, value: speedText(t.maxSpeedKmh))
        case .avgSpeed:
            StatTile(title: kind.title, value: speedText(t.avgSpeedKmh))
        case .range:
            StatTile(title: kind.title, value: d.rangeKm.map { distance($0) } ?? "–")
        case .odometer:
            StatTile(title: kind.title, value: d.odometerKm.map { distance($0, digits: 0) } ?? "–")
        case .mode:
            StatTile(title: kind.title, value: d.mode ?? "–")
        case .regen:
            StatTile(title: kind.title, value: d.regenLevel.map { "\($0)" } ?? "–")
        case .cruise:
            StatTile(title: kind.title, value: onOff(d.cruiseControl))
        case .taillight:
            StatTile(title: kind.title, value: onOff(d.taillight))
        case .minimap:
            if interacting && selected == .minimap {
                MapPlaceholder()
            } else {
                MiniMapView(loc: location)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.primary.opacity(0.2), lineWidth: 1))
            }
        }
    }

    private func onOff(_ b: Bool?) -> String {
        guard let b else { return "–" }
        return b ? tr("An", "On") : tr("Aus", "Off")
    }
    private func distance(_ km: Double, digits: Int = 2) -> String {
        String(format: "%.\(digits)f", useMph ? km * 0.621371 : km) + (useMph ? " mi" : " km")
    }
    private func speedText(_ kmh: Double) -> String {
        String(format: "%.0f ", useMph ? kmh * 0.621371 : kmh) + unit
    }
    private func clock(_ s: Double) -> String {
        let t = Int(s)
        return String(format: "%d:%02d:%02d", t / 3600, (t % 3600) / 60, t % 60)
    }
}

// MARK: - Senkrechter Balken (Akku links, Leistung rechts)
struct VerticalBar: View {
    let value: Double
    let icon: String
    let label: String
    let colors: [Color]

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            GeometryReader { g in
                ZStack(alignment: .bottom) {
                    Capsule().fill(Color.primary.opacity(0.10))
                    Capsule()
                        .fill(LinearGradient(colors: colors, startPoint: .bottom, endPoint: .top))
                        .frame(height: max(10, g.size.height * min(max(value, 0), 1)))
                }
            }
            .frame(width: 14)
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .animation(.easeOut(duration: 0.3), value: value)
    }
}

// MARK: - Ein Element, das man im Bearbeitungsmodus anfassen kann
struct EditableWidget: View {
    let item: DashWidget
    let others: [DashWidget]
    let canvas: CGSize
    let editing: Bool
    let selected: Bool
    let onSelect: () -> Void
    let onRemove: () -> Void
    let onCommit: (DashWidget) -> Void
    let onInteract: (Bool) -> Void
    let onBlocked: () -> Void
    let content: AnyView

    @State private var move = CGSize.zero
    @State private var grow = CGSize.zero
    @State private var pinch: CGFloat = 1
    @State private var active = false

    private let snap = 0.025
    private let minW = 0.175
    private let minH = 0.1

    /// Aktuelle Position und Größe, während man noch zieht.
    private func liveWidget() -> DashWidget {
        let cw = max(canvas.width, 1), ch = max(canvas.height, 1)
        var w = item.w * Double(pinch) + Double(grow.width / cw)
        var h = item.h * Double(pinch) + Double(grow.height / ch)
        w = min(max(w, minW), 1)
        h = min(max(h, minH), 1)
        var x = item.x + Double(move.width / cw)
        var y = item.y + Double(move.height / ch)
        x = min(max(x, 0), 1 - w)
        y = min(max(y, 0), 1 - h)
        var n = item
        n.x = x; n.y = y; n.w = w; n.h = h
        return n
    }

    private func isBlocked(_ w: DashWidget) -> Bool { others.contains { w.overlaps($0) } }

    private func begin() {
        if !active {
            active = true
            onSelect()
            onInteract(true)
        }
    }

    private func finish() {
        let live = liveWidget()
        func s(_ v: Double) -> Double { (v / snap).rounded() * snap }
        var n = live
        n.w = min(max(s(live.w), minW), 1)
        n.h = min(max(s(live.h), minH), 1)
        n.x = min(max(s(live.x), 0), 1 - n.w)
        n.y = min(max(s(live.y), 0), 1 - n.h)
        if n.x < snap { n.x = 0 }
        if n.y < snap { n.y = 0 }
        if 1 - (n.x + n.w) < snap { n.w = 1 - n.x }
        if 1 - (n.y + n.h) < snap { n.h = 1 - n.y }

        var result: DashWidget? = nil
        if !isBlocked(n) { result = n }
        else if !isBlocked(live) { result = live }

        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
            if let r = result { onCommit(r) } else { onBlocked() }
            move = .zero
            grow = .zero
            pinch = 1
        }
        active = false
        onInteract(false)
    }

    // Wichtig: Die Bewegung wird im festen Koordinatensystem der Fläche gemessen. Würde man sie am Element selbst
    // messen, das sich mit dem Finger mitbewegt, würde es ruckeln.
    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named("dashCanvas"))
            .onChanged { v in
                begin()
                move = v.translation
            }
            .onEnded { _ in finish() }
    }

    private var pinchGesture: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                begin()
                pinch = v.magnification
            }
            .onEnded { _ in finish() }
    }

    private var resizeGesture: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("dashCanvas"))
            .onChanged { v in
                begin()
                grow = v.translation
            }
            .onEnded { _ in finish() }
    }

    var body: some View {
        let live = liveWidget()
        let fw = live.w * canvas.width
        let fh = live.h * canvas.height
        let blockedNow = active && isBlocked(live)

        ZStack(alignment: .topLeading) {
            content.frame(width: fw, height: fh)
            if editing {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(blockedNow ? Color.red : (selected ? Color.cyan : Color.white.opacity(0.4)),
                            style: StrokeStyle(lineWidth: selected ? 2.5 : 1, dash: [6, 4]))
                    .frame(width: fw, height: fh)
                if blockedNow {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.red.opacity(0.18))
                        .frame(width: fw, height: fh)
                }
                Button(action: onRemove) {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundStyle(.white, .red)
                }
                .padding(5)
            }
        }
        .frame(width: fw, height: fh, alignment: .topLeading)
        .overlay(alignment: .bottomTrailing) {
            if editing && selected {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.cyan, in: Circle())
                    .padding(6)
                    .transition(.scale.combined(with: .opacity))
                    .highPriorityGesture(resizeGesture)
            }
        }
        .scaleEffect(editing && selected && active ? 1.02 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: active)
        .contentShape(Rectangle())
        .onTapGesture { if editing { onSelect() } }
        .gesture(moveGesture, including: editing ? .all : .none)
        .simultaneousGesture(pinchGesture, including: editing ? .all : .none)
        .position(x: live.x * canvas.width + fw / 2, y: live.y * canvas.height + fh / 2)
    }
}

// MARK: - Schwebendes Glas-Fenster für den Bearbeitungsmodus
struct EditPanel: View {
    @ObservedObject var layout: DashboardLayoutStore
    let onAdd: (WidgetKind) -> Void
    let onReset: () -> Void
    @AppStorage("speedStyle") private var speedStyle = "gauge"
    @AppStorage("language") private var language = "de"

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Picker("", selection: $speedStyle.animation(.spring(response: 0.5, dampingFraction: 0.85))) {
                    Text(tr("Digital", "Digital")).tag("digital")
                    Text(tr("Tacho", "Gauge")).tag("gauge")
                }
                .pickerStyle(.segmented)

                Button(action: onReset) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.body.weight(.semibold))
                        .frame(width: 40, height: 32)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(PressStyle())
                .foregroundStyle(.primary)
            }

            if layout.hidden.isEmpty {
                Text(tr("Alle Elemente sind auf dem Dashboard.", "All items are on the dashboard."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(height: 36)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(layout.hidden) { kind in
                            Button { onAdd(kind) } label: {
                                Label(kind.title, systemImage: "plus")
                                    .font(.footnote.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(.thinMaterial, in: Capsule())
                                    .overlay(Capsule().stroke(Color.white.opacity(0.15), lineWidth: 1))
                            }
                            .buttonStyle(PressStyle())
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(Color.white.opacity(0.18), lineWidth: 1))
        .shadow(color: .black.opacity(0.35), radius: 20, y: 8)
        .padding(.horizontal, 12)
    }
}

// MARK: - Kacheln (Schrift wächst mit, wenn man sie größer zieht)
struct StatTile: View {
    let title: String
    let value: String
    var sub: String? = nil
    var tint: Color? = nil

    var body: some View {
        GeometryReader { g in
            let s = min(max(min(g.size.height / 70, g.size.width / 105), 0.7), 2.6)
            VStack(spacing: 2 * s) {
                Text(title)
                    .font(.system(size: 12 * max(s, 0.85), weight: .medium))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 22 * s, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint ?? Color.primary)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.25), value: value)
                if let sub {
                    Text(sub)
                        .font(.system(size: 11 * max(s, 0.85)))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 6)
            .frame(width: g.size.width, height: g.size.height)
        }
        .glassCard()
    }
}

struct BrakeTile: View {
    let title: String
    let decel: Double

    var body: some View {
        GeometryReader { g in
            let s = min(max(min(g.size.height / 70, g.size.width / 105), 0.7), 2.6)
            let level = min(max(decel / 3.0, 0), 1)
            VStack(spacing: 4 * s) {
                Text(title)
                    .font(.system(size: 12 * max(s, 0.85), weight: .medium))
                    .foregroundStyle(.secondary)
                Text(String(format: "%.1f m/s²", decel))
                    .font(.system(size: 20 * s, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                ProgressView(value: level)
                    .tint(level > 0.66 ? .red : (level > 0.33 ? .orange : .green))
                    .padding(.horizontal, 10)
                    .animation(.easeOut(duration: 0.2), value: level)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .glassCard()
    }
}

struct MotorTile: View {
    let title: String
    let temp: Double?
    let warnAt: Double
    let blinkOn: Bool
    let useF: Bool

    private var hot: Bool { (temp ?? 0) >= warnAt }
    private var iconColor: Color { hot ? (blinkOn ? .red : .gray) : .gray }

    var body: some View {
        GeometryReader { g in
            let s = min(max(min(g.size.height / 95, g.size.width / 130), 0.65), 2.6)
            Group {
                if g.size.height < 64 {
                    HStack(spacing: 8) {
                        icon(24)
                        Text(tempString(temp, f: useF))
                            .font(.system(size: 22 * s, weight: .heavy, design: .rounded))
                            .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                    }
                } else {
                    VStack(spacing: 4 * s) {
                        icon(34 * s)
                        Text(tempString(temp, f: useF))
                            .font(.system(size: 34 * s, weight: .heavy, design: .rounded))
                            .monospacedDigit().minimumScaleFactor(0.5).lineLimit(1)
                        Text(hot ? tr("Pause machen", "Take a break") : title)
                            .font(.system(size: 12 * max(s, 0.85)))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 6)
            .frame(width: g.size.width, height: g.size.height)
        }
        .glassCard(corner: 20)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .stroke(Color.red, lineWidth: hot ? 2 : 0))
        .animation(.easeInOut(duration: 0.3), value: hot)
    }

    private func icon(_ size: CGFloat) -> some View {
        MotorIcon()
            .stroke(iconColor, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .animation(.easeInOut(duration: 0.25), value: blinkOn)
    }
}

struct MotorIcon: Shape {
    func path(in r: CGRect) -> Path {
        let s = r.width / 32
        var p = Path()
        p.addRoundedRect(in: CGRect(x: 7 * s, y: 9 * s, width: 14 * s, height: 14 * s),
                         cornerSize: CGSize(width: 2.5 * s, height: 2.5 * s))
        for x in [11.0, 15.0] { p.move(to: CGPoint(x: x * s, y: 9 * s)); p.addLine(to: CGPoint(x: x * s, y: 23 * s)) }
        p.move(to: CGPoint(x: 21 * s, y: 16 * s)); p.addLine(to: CGPoint(x: 27 * s, y: 16 * s))
        p.move(to: CGPoint(x: 7 * s, y: 13 * s));  p.addLine(to: CGPoint(x: 4 * s, y: 13 * s))
        p.move(to: CGPoint(x: 7 * s, y: 19 * s));  p.addLine(to: CGPoint(x: 4 * s, y: 19 * s))
        return p
    }
}
