//
//  LocationPickerView.swift
//  ELEC3644
//
//  Created by Tvesha Kumar on 1/11/2026.
//

import SwiftUI
import MapKit
import CoreLocation
import Combine           // <-- required for ObservableObject

struct LocationPickerView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var locationName: String?
    @Binding var coordinate: CLLocationCoordinate2D?

    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var searchQuery = ""
    @State private var searchResults: [MKMapItem] = []
    @State private var selectedItem: MKMapItem?
    @State private var isReverseGeocoding = false

    @StateObject private var completer = LocationSearchCompleter()
    @StateObject private var locManager = LocationPermissionManager()

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {

                // MARK: Map + tap-to-pin
                MapReader { proxy in
                    Map(position: $cameraPosition, selection: $selectedItem) {
                        if let coordinate {
                            Marker(locationName ?? "Selected", coordinate: coordinate)
                                .tint(.purple)
                        }
                        ForEach(searchResults, id: \.self) { item in
                            // iOS 26: use `item.location` instead of `item.placemark`
                            Marker(item.name ?? "Result",
                                   coordinate: item.location.coordinate)
                                .tint(.orange)
                        }
                    }
                    .mapControls {
                        MapCompass()
                        MapScaleView()
                    }
                    .onTapGesture { screenPoint in
                        if let tapped = proxy.convert(screenPoint, from: .local) {
                            dropPin(at: tapped)
                        }
                    }
                }
                .ignoresSafeArea(edges: .bottom)

                VStack(spacing: 8) {
                    searchBar
                    if !completer.results.isEmpty && !searchQuery.isEmpty {
                        suggestionsList
                    }
                }
                .padding(.top, 8)

                VStack {
                    Spacer()
                    bottomBar.padding(.bottom, 12)
                }
            }
            .navigationTitle("Choose Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use") { dismiss() }
                        .disabled(coordinate == nil)
                }
            }
            .onAppear {
                if let coordinate {
                    cameraPosition = .region(MKCoordinateRegion(
                        center: coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                    ))
                }
            }
            .onChange(of: locManager.lastLocation) { _, new in
                guard let new, coordinate == nil else { return }
                cameraPosition = .region(MKCoordinateRegion(
                    center: new.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
                ))
            }
        }
    }

    // MARK: - Search bar

    private var searchBar: some View {
        HStack {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search a place…", text: $searchQuery)
                .textFieldStyle(.plain)
                .submitLabel(.search)
                .onSubmit { runSearch() }
                .onChange(of: searchQuery) { _, v in
                    completer.update(query: v)
                }
            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                    searchResults = []
                    completer.update(query: "")
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }

    // MARK: - Suggestions

    private var suggestionsList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(completer.results, id: \.self) { result in
                Button {
                    resolveAndSelect(result)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.title).font(.subheadline.weight(.medium))
                        if !result.subtitle.isEmpty {
                            Text(result.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Divider()
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(.horizontal)
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button {
                locManager.requestLocation()
            } label: {
                Label("My Location", systemImage: "location.fill")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            if isReverseGeocoding {
                ProgressView()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
            } else if let coordinate {
                Text(String(format: "%.4f, %.4f",
                            coordinate.latitude, coordinate.longitude))
                    .font(.caption.monospaced())
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Actions

    private func dropPin(at coord: CLLocationCoordinate2D) {
        coordinate = coord
        searchResults = []
        searchQuery = ""
        completer.update(query: "")

        isReverseGeocoding = true

        let location = CLLocation(latitude: coord.latitude, longitude: coord.longitude)

        if #available(iOS 26.0, *) {
            let request = MKReverseGeocodingRequest(location: location)
            Task {
                do {
                    let mapItems = try await request?.mapItems ?? []
                    await MainActor.run {
                        isReverseGeocoding = false
                        if let item = mapItems.first {
                            let parts = [
                                item.name,
                                //
                                item.address?.fullAddress
                            ].compactMap { $0 }
                            locationName = parts.isEmpty
                                ? "Dropped Pin"
                                : parts.joined(separator: ", ")
                        } else {
                            locationName = "Dropped Pin"
                        }
                    }
                } catch {
                    await MainActor.run {
                        isReverseGeocoding = false
                        locationName = "Dropped Pin"
                        print("Reverse geocoding failed:", error)
                    }
                }
            }
        } else {
            // Fallback for iOS < 26 — CLGeocoder still compiles there
            CLGeocoder().reverseGeocodeLocation(location) { placemarks, _ in
                DispatchQueue.main.async {
                    isReverseGeocoding = false
                    if let pm = placemarks?.first {
                        let name = [pm.name, pm.locality, pm.administrativeArea]
                            .compactMap { $0 }
                            .joined(separator: ", ")
                        locationName = name.isEmpty ? "Dropped Pin" : name
                    } else {
                        locationName = "Dropped Pin"
                    }
                }
            }
        }
    }

    private func runSearch() {
        guard !searchQuery.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = searchQuery
        MKLocalSearch(request: request).start { response, _ in
            DispatchQueue.main.async {
                searchResults = response?.mapItems ?? []
                if let first = searchResults.first {
                    selectMapItem(first)
                }
            }
        }
    }

    private func resolveAndSelect(_ completion: MKLocalSearchCompletion) {
        let request = MKLocalSearch.Request(completion: completion)
        MKLocalSearch(request: request).start { response, _ in
            guard let item = response?.mapItems.first else { return }
            DispatchQueue.main.async {
                selectMapItem(item)
                searchResults = response?.mapItems ?? []
                searchQuery = item.name ?? ""
                completer.update(query: "")
            }
        }
    }

    private func selectMapItem(_ item: MKMapItem) {
        selectedItem = item
        locationName = item.name
        // iOS 26: item.location.coordinate replaces item.placemark.coordinate
        coordinate = item.location.coordinate
        cameraPosition = .region(MKCoordinateRegion(
            center: item.location.coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
        ))
    }
}

// MARK: - Autocomplete

@MainActor
final class LocationSearchCompleter: NSObject, ObservableObject,
    @preconcurrency MKLocalSearchCompleterDelegate {
    @Published var results: [MKLocalSearchCompletion] = []
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func update(query: String) {
        if query.isEmpty { results = [] }
        else { completer.queryFragment = query }
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        self.results = Array(completer.results.prefix(6))
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        print("Completer error:", error)
    }
}

// MARK: - Location permission / current location

final class LocationPermissionManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var lastLocation: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        authorizationStatus = manager.authorizationStatus
    }

    func requestLocation() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        @unknown default:
            break
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if manager.authorizationStatus == .authorizedWhenInUse
            || manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        lastLocation = locations.last
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error:", error)
    }
}

#Preview("iPhone 17 Pro", traits: .fixedLayout(width: 402, height: 874)) {
    LocationPickerView(
        locationName: .constant(nil),
        coordinate: .constant(nil)
    )
}
