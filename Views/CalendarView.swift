//
//  CalendarView.swift
//  
//
//  Created by Tvesha Kumar on 27/10/2026.
//

import SwiftUI

struct CalendarView: View {
    @EnvironmentObject var store: JournalStore
    @State private var month: Date = Date()
    @State private var showSettings = false

    private let cal = Calendar.current

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                // Header
                HStack {
                    Text("Calendar").font(.largeTitle.bold())
                    Spacer()
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                            .font(.title2)
                            .foregroundStyle(.purple)
                    }
                }
                .padding(.horizontal)

                // Month switcher
                HStack {
                    Button { shiftMonth(-1) } label: {
                        Image(systemName: "chevron.left").font(.headline)
                    }
                    Spacer()
                    Text(month.formatted(.dateTime.month(.wide).year()))
                        .font(.headline)
                    Spacer()
                    Button { shiftMonth(1) } label: {
                        Image(systemName: "chevron.right").font(.headline)
                    }
                }
                .padding(.horizontal)

                // Weekday header
                HStack(spacing: 0) {
                    ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"], id: \.self) {
                        Text($0).font(.caption2.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 8)

                // Grid
                GridMonthView(month: month, entries: store.entries)

                Spacer()
            }
            .padding(.bottom, 100)
            .background(Color(.systemGroupedBackground))
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }

    private func shiftMonth(_ delta: Int) {
        if let new = cal.date(byAdding: .month, value: delta, to: month) {
            month = new
        }
    }
}

struct GridMonthView: View {
    let month: Date
    let entries: [JournalEntry]
    private let cal = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        let days = daysInMonth()
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(days, id: \.self) { date in
                DayCell(date: date,
                        isCurrentMonth: cal.isDate(date, equalTo: month, toGranularity: .month),
                        entries: entries.filter { cal.isDate($0.startDate, inSameDayAs: date) })
            }
        }
        .padding(.horizontal, 8)
    }

    private func daysInMonth() -> [Date] {
        guard let range = cal.range(of: .day, in: .month, for: month),
              let first = cal.date(from: cal.dateComponents([.year, .month], from: month))
        else { return [] }
        let weekday = cal.component(.weekday, from: first) // 1 = Sun
        let leading = weekday - 1

        var days: [Date] = []
        // Leading days from prev month
        if leading > 0 {
            for i in stride(from: leading, to: 0, by: -1) {
                if let d = cal.date(byAdding: .day, value: -i, to: first) {
                    days.append(d)
                }
            }
        }
        // Current month
        for day in range {
            if let d = cal.date(byAdding: .day, value: day - 1, to: first) {
                days.append(d)
            }
        }
        // Trailing to fill grid
        while days.count % 7 != 0 {
            if let last = days.last,
               let d = cal.date(byAdding: .day, value: 1, to: last) {
                days.append(d)
            }
        }
        return days
    }
}

struct DayCell: View {
    let date: Date
    let isCurrentMonth: Bool
    let entries: [JournalEntry]

    private var dayNumber: String {
        "\(Calendar.current.component(.day, from: date))"
    }
    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    var body: some View {
        VStack(spacing: 3) {
            Text(dayNumber)
                .font(.caption.weight(isToday ? .bold : .regular))
                .foregroundStyle(
                    isToday ? .white :
                    (isCurrentMonth ? .primary : .secondary)
                )
                .frame(width: 24, height: 24)
                .background(
                    Circle().fill(isToday ? Color.purple : .clear)
                )

            // Up to 2 event chips
            VStack(spacing: 2) {
                ForEach(entries.prefix(2)) { e in
                    Text(e.text.isEmpty ? e.emotion.name : e.text)
                        .font(.system(size: 7))
                        .lineLimit(1)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .frame(maxWidth: .infinity)
                        .background(e.emotion.color)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
            }
        }
        .frame(minHeight: 48, alignment: .top)
        .opacity(isCurrentMonth ? 1 : 0.35)
        .padding(2)
    }
}
