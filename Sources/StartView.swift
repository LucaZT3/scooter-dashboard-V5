import SwiftUI

struct StartView: View {
    @EnvironmentObject var scooter: ScooterManager
    @AppStorage("language") private var language = "de"
    @State private var showDashboard = false
    @State private var showSettings = false
    @State private var appeared = false
    @State private var floating = false

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape.fill")
                            .font(.body.weight(.semibold))
                            .frame(width: 44, height: 44)
                            .background(.ultraThinMaterial, in: Circle())
                            .overlay(Circle().stroke(Color.white.opacity(0.15), lineWidth: 1))
                    }
                    .buttonStyle(PressStyle())
                    .foregroundStyle(.primary)
                }
                .appear(appeared, delay: 0)

                hero
                    .frame(height: 250)
                    .appear(appeared, delay: 0.05)

                VStack(spacing: 10) {
                    Text("Scooter Dashboard")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                    statusPill
                }
                .appear(appeared, delay: 0.12)

                scanButton
                    .padding(.top, 26)
                    .appear(appeared, delay: 0.2)

                nearby
                    .padding(.top, 18)
                    .appear(appeared, delay: 0.28)

                Spacer(minLength: 0)

                bottomBar
                    .appear(appeared, delay: 0.36)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .onAppear {
            appeared = true
            floating = true
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .fullScreenCover(isPresented: $showDashboard) { DashboardView() }
    }

    // MARK: Hero mit Radar-Ringen
    private var hero: some View {
        ZStack {
            // Ruhige Ringe im Hintergrund
            ForEach(0..<3) { i in
                Circle()
                    .stroke(Color.primary.opacity(0.07 - Double(i) * 0.015), lineWidth: 1)
                    .frame(width: 130 + CGFloat(i) * 62, height: 130 + CGFloat(i) * 62)
            }

            // Pulsierende Wellen, solange gesucht wird
            TimelineView(.animation(minimumInterval: 1 / 30, paused: !scooter.isScanning)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(0..<3) { i in
                        let p = ((t / 2.4) + Double(i) / 3).truncatingRemainder(dividingBy: 1)
                        Circle()
                            .stroke(LinearGradient(colors: [.cyan, .blue], startPoint: .top, endPoint: .bottom), lineWidth: 2)
                            .frame(width: 120, height: 120)
                            .scaleEffect(0.8 + p * 1.5)
                            .opacity(scooter.isScanning ? (1 - p) * 0.8 : 0)
                    }
                }
            }

            Circle()
                .fill(.ultraThinMaterial)
                .frame(width: 112, height: 112)
                .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                .shadow(color: .blue.opacity(0.35), radius: 24)

            Image(systemName: "scooter")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                .offset(y: floating ? -4 : 4)
                .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: floating)
        }
    }

    private var statusPill: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(scooter.isScanning ? Color.orange : Color.green)
                .frame(width: 8, height: 8)
            Text(scooter.statusText)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
        .animation(.easeInOut(duration: 0.3), value: scooter.statusText)
    }

    private var scanColors: [Color] {
        let idle: [Color] = [Color.cyan, Color.blue]
        let busy: [Color] = [Color.orange, Color.pink]
        return scooter.isScanning ? busy : idle
    }

    private var scanShadow: Color {
        let c: Color = scooter.isScanning ? Color.orange : Color.blue
        return c.opacity(0.45)
    }

    private var scanButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                scooter.isScanning ? scooter.stopScan() : scooter.startScan()
            }
        } label: {
            Label(scooter.isScanning ? tr("Suche stoppen", "Stop searching") : tr("Roller suchen", "Find scooters"),
                  systemImage: scooter.isScanning ? "stop.fill" : "dot.radiowaves.left.and.right")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(
                    LinearGradient(colors: scanColors,
                                   startPoint: .leading, endPoint: .trailing),
                    in: Capsule()
                )
                .shadow(color: scanShadow, radius: 16, y: 6)
        }
        .buttonStyle(PressStyle())
    }

    // MARK: Gefundene Roller
    private var nearby: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                if scooter.found.isEmpty {
                    Text(scooter.isScanning
                         ? tr("Suche läuft …", "Searching …")
                         : tr("Tippe auf „Roller suchen“, um Roller in der Nähe zu finden.",
                              "Tap “Find scooters” to look for scooters nearby."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 10)
                        .transition(.opacity)
                }
                ForEach(scooter.found) { s in
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        scooter.connect(s)
                        showDashboard = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "scooter")
                                .font(.title3)
                                .frame(width: 42, height: 42)
                                .background(Color.blue.opacity(0.18), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).font(.headline)
                                Text("\(s.rssi) dBm").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "cellularbars",
                                  variableValue: min(max(Double(s.rssi + 90) / 50, 0), 1))
                                .foregroundStyle(.cyan)
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .glassCard(corner: 20)
                    }
                    .buttonStyle(PressStyle())
                    .foregroundStyle(.primary)
                    .transition(.move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.95)))
                }
            }
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: scooter.found.count)
        }
        .frame(maxHeight: 220)
    }

    private var bottomBar: some View {
        VStack(spacing: 12) {
            Toggle(tr("Alle Bluetooth-Geräte zeigen", "Show all Bluetooth devices"), isOn: $scooter.showAllDevices)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                scooter.startDemo()
                showDashboard = true
            } label: {
                Label(tr("Demo-Modus", "Demo mode"), systemImage: "play.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .glassCard(corner: 25)
            }
            .buttonStyle(PressStyle())
            .foregroundStyle(.primary)
        }
    }
}
