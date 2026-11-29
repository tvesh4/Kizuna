//
//  JournalDrawingPreview.swift
//  Kizuna
//
//  Created by Yeji Byun on 21/11/2026.
//


import SwiftUI
import PencilKit
import UIKit

struct JournalDrawingPreview: View {
    let data: Data
    let displayScale: CGFloat

    private var image: UIImage? {
        guard let drawing = try? PKDrawing(data: data),
              !drawing.strokes.isEmpty else {
            return nil
        }

        return drawing.image(
            from: drawing.bounds.insetBy(dx: -8, dy: -8),
            scale: displayScale
        )
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Attached drawing")
            } else {
                Label(
                    "Drawing couldn't be displayed",
                    systemImage: "exclamationmark.triangle"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground)
        )
        .clipShape(
            RoundedRectangle(
                cornerRadius: 14,
                style: .continuous
            )
        )
    }
}