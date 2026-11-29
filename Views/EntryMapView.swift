//
//  EntryMapView.swift
//  ELEC3644
//
//  Created by Tvesha Kumar on 1/11/2026.
//


import SwiftUI
import MapKit

struct EntryMapView: View {
    let entry: JournalEntry

    var body: some View {
        if let coord = entry.coordinate {
            VStack(alignment: .leading, spacing: 6) {
                if let name = entry.locationName {
                    Label(name, systemImage: "mappin.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.purple)
                }

                Map(initialPosition: .region(
                    MKCoordinateRegion(
                        center: coord,
                        span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                    )
                )) {
                    Marker(entry.locationName ?? "Here", coordinate: coord)
                        .tint(.purple)
                }
                .aspectRatio(1.8, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .allowsHitTesting(false)
            }
        }
    }
}
