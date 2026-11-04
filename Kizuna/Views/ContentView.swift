//
//  ContentView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

enum AppTab { case home, calendar, list, search }

struct ContentView: View {
    @EnvironmentObject var store: JournalStore
    @State private var tab: AppTab = .home
    @State private var showAdd = false

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .home:     HomeView()
                case .calendar: CalendarView()
                case .list:     ListView()
                case .search:   SearchView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            TabBarView(tab: $tab, onAdd: { showAdd = true })
        }
        .ignoresSafeArea(.keyboard)
        .sheet(isPresented: $showAdd) {
            AddEntryView()
        }
    }
}
