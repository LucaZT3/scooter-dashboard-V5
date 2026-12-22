import Foundation
import CoreBluetooth
import Combine

struct ScooterData {
    var speedKmh: Double = 0
    var batteryPercent: Int = 0
    var voltage: Double = 0
    var current: Double = 0
    var motorTemp: Double? = nil        // nicht jedes Segway-Modell meldet das
    var controllerTemp: Double? = nil
    var batteryTemp: Double? = nil
    // Optional: nur wenn das Roller-Modell es über Bluetooth liefert
    var brakeLever: Double? = nil       // Bremshebel in %
    var odometerKm: Double? = nil
    var rangeKm: Double? = nil
    var mode: String? = nil
    var regenLevel: Int? = nil
    var cruiseControl: Bool? = nil
    var taillight: Bool? = nil
    var firmware: String? = nil
    var serial: String? = nil

    var powerWatt: Double { voltage * current }
}

/// Fahrtdaten, die die App selbst aus der Geschwindigkeit berechnet (unabhängig vom Rollermodell).
struct TripStats {
    var distanceKm = 0.0
    var movingSeconds = 0.0
    var maxSpeedKmh = 0.0
    var brakeDecel = 0.0                // Verzögerung in m/s², geglättet
    var avgSpeedKmh: Double { movingSeconds > 0 ? distanceKm / (movingSeconds / 3600) : 0 }
}

struct FoundScooter: Identifiable {
    let id: UUID
    let name: String
    let rssi: Int
    let peripheral: CBPeripheral?
}

final class ScooterManager: NSObject, ObservableObject {
    @Published var found: [FoundScooter] = []
    @Published var data = ScooterData()
    @Published var trip = TripStats()
    @Published var isScanning = false
    @Published var isConnected = false
    @Published var statusText = tr("Bereit", "Ready")
    @Published var demoMode = false
    @Published var showAllDevices = false

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var demoTimer: Timer?
    private var pollTimer: Timer?
    private var txChar: CBCharacteristic?
    private var lastSample: (speed: Double, time: Date)?

    // Nordic UART Service (Ninebot/Xiaomi-Familie)
    private let serviceUUID = CBUUID(string: "6E400001-B5A3-F393-E0A9-E50E24DCCA9E")
    private let txUUID      = CBUUID(string: "6E400002-B5A3-F393-E0A9-E50E24DCCA9E")
    private let rxUUID      = CBUUID(string: "6E400003-B5A3-F393-E0A9-E50E24DCCA9E")

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: Neue Daten übernehmen und Fahrtwerte berechnen
    func apply(_ d: ScooterData) {
        let now = Date()
        if let last = lastSample {
            let dt = now.timeIntervalSince(last.time)
            if dt > 0 && dt < 2 {
                trip.distanceKm += (d.speedKmh + last.speed) / 2 * dt / 3600
                if d.speedKmh > 1 { trip.movingSeconds += dt }
                let decel = (last.speed - d.speedKmh) / 3.6 / dt      // positiv = Bremsen
                trip.brakeDecel = 0.6 * trip.brakeDecel + 0.4 * max(0, decel)
            }
        }
        trip.maxSpeedKmh = max(trip.maxSpeedKmh, d.speedKmh)
        lastSample = (d.speedKmh, now)
        data = d
    }

    func resetTrip() {
        trip = TripStats()
        lastSample = nil
    }

    // MARK: Scan
    func startScan() {
        guard central.state == .poweredOn else { statusText = tr("Bluetooth ist aus", "Bluetooth is off"); return }
        found.removeAll()
        isScanning = true
        statusText = tr("Suche Roller …", "Searching for scooters …")
        central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
    }

    func stopScan() {
        central.stopScan()
        isScanning = false
    }

    private func looksLikeSegway(_ name: String) -> Bool {
        let n = name.lowercased()
        return n.contains("ninebot") || n.contains("segway") || n.hasPrefix("nb") || n.hasPrefix("ns")
    }

    // MARK: Verbinden
    func connect(_ scooter: FoundScooter) {
        guard let p = scooter.peripheral else { return }
        stopScan()
        statusText = tr("Verbinde mit \(scooter.name) …", "Connecting to \(scooter.name) …")
        peripheral = p
        p.delegate = self
        central.connect(p)
    }

    func disconnect() {
        pollTimer?.invalidate()
        demoTimer?.invalidate()
        if let p = peripheral { central.cancelPeripheralConnection(p) }
        isConnected = false
        demoMode = false
        data = ScooterData()
        lastSample = nil
        statusText = tr("Getrennt", "Disconnected")
    }

    // MARK: Demo-Modus (Testdaten)
    func startDemo() {
        demoMode = true
        isConnected = true
        resetTrip()
        statusText = tr("Demo-Modus", "Demo mode")
        var t = 0.0
        demoTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self else { return }
            t += 0.2
            var d = ScooterData(
                speedKmh: max(0, 24 + 18 * sin(t / 3)),
                batteryPercent: max(5, 87 - Int(t / 20)),
                voltage: 40.2 + sin(t / 6),
                current: 3 + 2 * sin(t / 3),
                motorTemp: 102 + 23 * sin(t / 10),
                controllerTemp: 54 + 4 * sin(t / 25),
                batteryTemp: 29 + 2 * sin(t / 40)
            )
            d.odometerKm = 1234.5
            d.rangeKm = Double(d.batteryPercent) * 0.35
            d.mode = "Drive"
            d.regenLevel = 2
            d.cruiseControl = false
            d.taillight = true
            d.firmware = "Demo"
            d.serial = "DEMO"
            self.apply(d)
        }
    }
}

// MARK: - CoreBluetooth
extension ScooterManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        statusText = central.state == .poweredOn ? tr("Bereit", "Ready")
                                                 : tr("Bluetooth nicht verfügbar", "Bluetooth unavailable")
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? ""
        guard !name.isEmpty else { return }
        guard showAllDevices || looksLikeSegway(name) else { return }
        guard !found.contains(where: { $0.id == peripheral.identifier }) else { return }
        found.append(FoundScooter(id: peripheral.identifier, name: name, rssi: RSSI.intValue, peripheral: peripheral))
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        isConnected = true
        statusText = tr("Verbunden", "Connected")
        peripheral.discoverServices([serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        statusText = tr("Verbindung fehlgeschlagen", "Connection failed")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        isConnected = false
        statusText = tr("Verbindung verloren", "Connection lost")
    }
}

extension ScooterManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        peripheral.services?.forEach { peripheral.discoverCharacteristics([txUUID, rxUUID], for: $0) }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for c in service.characteristics ?? [] {
            if c.uuid == rxUUID { peripheral.setNotifyValue(true, for: c) }
            if c.uuid == txUUID { txChar = c }
        }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.requestData()
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let bytes = characteristic.value else { return }
        parse(bytes)
    }

    // TODO: Hier kommt das modellspezifische Segway-Protokoll hin.
    private func requestData() {
        guard let p = peripheral, let tx = txChar else { return }
        _ = p; _ = tx
        // p.writeValue(Data([...]), for: tx, type: .withoutResponse)
    }

    private func parse(_ bytes: Data) {
        // TODO: bytes -> ScooterData bauen und dann apply(d) aufrufen.
    }
}
