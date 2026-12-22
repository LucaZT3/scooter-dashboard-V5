import SwiftUI
import MapKit
import CoreLocation

/// Liefert Position, Fahrtrichtung und die gefahrene Spur vom GPS des iPhones.
/// Wird vom Dashboard gehalten, damit die Karte beim Ziehen neu aufgebaut werden kann, ohne Daten zu verlieren.
final class LocationHelper: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var location: CLLocation?
    @Published var heading: CLLocationDirection = 0
    @Published var status: CLAuthorizationStatus = .notDetermined
    @Published var trail: [CLLocationCoordinate2D] = []

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .otherNavigation
        manager.distanceFilter = 2
        status = manager.authorizationStatus
    }

    func start() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            manager.startUpdatingLocation()
        }
    }

    func stop() { manager.stopUpdatingLocation() }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        status = manager.authorizationStatus
        if status == .authorizedWhenInUse || status == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        location = l
        trail.append(l.coordinate)
        if trail.count > 300 { trail.removeFirst() }
        if l.course >= 0 && l.speed > 1 { heading = l.course }
    }
}

struct MiniMapView: View {
    @ObservedObject var loc: LocationHelper
    @AppStorage("mapDistance") private var mapDistance = 300.0
    @AppStorage("mapFollowsHeading") private var followsHeading = true
    @AppStorage("language") private var language = "de"
    @State private var position: MapCameraPosition = .automatic

    private var denied: Bool { loc.status == .denied || loc.status == .restricted }

    var body: some View {
        ZStack {
            Map(position: $position, interactionModes: []) {
                UserAnnotation()
                if loc.trail.count > 1 {
                    MapPolyline(coordinates: loc.trail).stroke(.blue, lineWidth: 4)
                }
            }
            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
            .mapControls { }

            if denied {
                Text(tr("Standort erlauben:\nEinstellungen › Datenschutz › Ortungsdienste",
                        "Allow location:\nSettings › Privacy › Location Services"))
                    .font(.caption2).multilineTextAlignment(.center)
                    .padding(8).background(.ultraThinMaterial)
            } else if loc.location == nil {
                ProgressView()
            }
        }
        .onAppear {
            if let l = loc.location { updateCamera(l, animated: false) }
        }
        .onReceive(loc.$location.compactMap { $0 }) { l in updateCamera(l, animated: true) }
        .onChange(of: mapDistance) { _ in
            if let l = loc.location { updateCamera(l, animated: true) }
        }
    }

    private func updateCamera(_ l: CLLocation, animated: Bool) {
        let cam = MapCamera(centerCoordinate: l.coordinate,
                            distance: mapDistance,
                            heading: followsHeading ? loc.heading : 0,
                            pitch: 0)
        if animated {
            withAnimation(.linear(duration: 0.6)) { position = .camera(cam) }
        } else {
            position = .camera(cam)
        }
    }
}

/// Leichter Platzhalter, der beim Ziehen und Zoomen statt der echten Karte gezeigt wird (sonst ruckelt es).
struct MapPlaceholder: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(colors: [Color.blue.opacity(0.25), Color.purple.opacity(0.18)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            Image(systemName: "map.fill")
                .font(.title)
                .foregroundStyle(.secondary)
        }
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.primary.opacity(0.15), lineWidth: 1))
    }
}
