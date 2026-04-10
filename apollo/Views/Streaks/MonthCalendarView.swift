import SwiftUI

struct MonthCalendarView: View {
    let month: Date
    let activeDates: Set<String>

    private let weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    private var calendarDays: [CalendarDay] {
        let cal = Calendar.current
        guard let range = cal.range(of: .day, in: .month, for: month),
              let firstOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: month)) else {
            return []
        }

        // Monday = 2 in Calendar, Sunday = 1. We want Monday-starting weeks.
        var weekdayOfFirst = cal.component(.weekday, from: firstOfMonth)
        // Convert to Monday=0 index
        let offset = (weekdayOfFirst + 5) % 7

        var days: [CalendarDay] = []
        // Empty leading cells
        for _ in 0..<offset {
            days.append(CalendarDay(day: 0, dateString: "", isToday: false))
        }
        for day in range {
            if let date = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                let ds = DateHelpers.dateString(from: date)
                let isToday = cal.isDateInToday(date)
                days.append(CalendarDay(day: day, dateString: ds, isToday: isToday))
            }
        }
        return days
    }

    var body: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(weekdays, id: \.self) { day in
                    Text(day)
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }

                ForEach(calendarDays) { cell in
                    if cell.day == 0 {
                        Text("")
                            .frame(height: 36)
                    } else {
                        let isActive = activeDates.contains(cell.dateString)
                        ZStack {
                            if isActive {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(.orange.opacity(0.2))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .strokeBorder(.orange, lineWidth: 1)
                                    )
                            }
                            if cell.isToday {
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(.primary, lineWidth: 1.5)
                            }
                            VStack(spacing: 0) {
                                Text("\(cell.day)")
                                    .font(.caption.weight(isActive ? .bold : .regular))
                                if isActive {
                                    Text("🔥")
                                        .font(.system(size: 10))
                                }
                            }
                        }
                        .frame(height: 36)
                    }
                }
            }
        }
    }
}

private struct CalendarDay: Identifiable {
    let id = UUID()
    let day: Int
    let dateString: String
    let isToday: Bool
}
