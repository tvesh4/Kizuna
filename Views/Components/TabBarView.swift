//
//  TabBarView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

struct TabBarView: View {
    @Binding var tab: AppTab
    var onAdd: () -> Void

    var body: some View {
        HStack(spacing: 18) {
            // Purple pill container for the 4 tabs
            HStack(spacing: 22) {
                tabButton(.home,     icon: "house")
                tabButton(.calendar, icon: "calendar")
                tabButton(.list,     icon: "list.bullet")
                tabButton(.search,   icon: "magnifyingglass")
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 14)
            .background(
                Capsule()
                    .fill(Color(.systemBackground))
                    .overlay(Capsule().stroke(Color.purple.opacity(0.5), lineWidth: 2))
            )

            // Separated Add button
            Button(action: onAdd) {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.purple)
                    .frame(width: 52, height: 52)
                    .background(
                        Circle()
                            .fill(Color(.systemBackground))
                            .overlay(Circle().stroke(Color.purple.opacity(0.5), lineWidth: 2))
                    )
            }
        }
        .padding(.bottom, 12)
    }

    private func tabButton(_ t: AppTab, icon: String) -> some View {
        Button {
            tab = t
        } label: {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundStyle(tab == t ? .purple : .gray)
                .frame(width: 44, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(tab == t ? Color.purple.opacity(0.15) : .clear)
                )
        }
    }
}
