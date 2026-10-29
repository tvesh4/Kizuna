//
//  JournalTheme.swift
//  ELEC3644
//
//  Created by Yeji Byun on 29/10/2026.
//


import SwiftUI

enum JournalTheme {
    static let accent = Color(
        red: 0.18,
        green: 0.47,
        blue: 0.57
    )

    static let sky = Color(
        red: 0.80,
        green: 0.89,
        blue: 0.98
    )

    static let mint = Color(
        red: 0.81,
        green: 0.94,
        blue: 0.89
    )

    static let lilac = Color(
        red: 0.89,
        green: 0.87,
        blue: 0.97
    )
}

// Full-screen background shared by all tabs.
struct JournalBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(
            colors: colorScheme == .dark
                ? [
                    Color(red: 0.08, green: 0.15, blue: 0.20),
                    Color(red: 0.09, green: 0.18, blue: 0.17),
                    Color(red: 0.15, green: 0.14, blue: 0.21)
                ]
                : [
                    JournalTheme.sky,
                    JournalTheme.mint,
                    JournalTheme.lilac
                ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

// A slightly stronger gradient for featured cards.
struct JournalFeatureGradient: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        LinearGradient(
            colors: colorScheme == .dark
                ? [
                    JournalTheme.accent.opacity(0.35),
                    Color.teal.opacity(0.20),
                    Color.indigo.opacity(0.25)
                ]
                : [
                    JournalTheme.sky,
                    JournalTheme.mint,
                    JournalTheme.lilac
                ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// A reusable rounded panel that allows some gradient to show through.
private struct JournalSurfaceModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(
                    cornerRadius: radius,
                    style: .continuous
                )
                .fill(
                    Color(.secondarySystemGroupedBackground)
                        .opacity(colorScheme == .dark ? 0.94 : 0.86)
                )
            }
            .overlay {
                RoundedRectangle(
                    cornerRadius: radius,
                    style: .continuous
                )
                .stroke(
                    Color.primary.opacity(0.055),
                    lineWidth: 1
                )
            }
            .shadow(
                color: .black.opacity(0.035),
                radius: 12,
                x: 0,
                y: 5
            )
    }
}

extension View {
    func journalSurface(radius: CGFloat = 24) -> some View {
        modifier(JournalSurfaceModifier(radius: radius))
    }
}