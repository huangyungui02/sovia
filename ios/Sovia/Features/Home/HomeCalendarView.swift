import SwiftUI

struct HomeCalendarView: View {
    @Binding var selectedDate: Date
    let today: Date
    let completedDates: [Date]

    @State private var visibleWeek: Int? = 0
    @ScaledMetric(relativeTo: .body) private var weekHeight = 84
    private let calendar = Calendar.current

    private var currentWeek: Date {
        calendar.dateInterval(of: .weekOfYear, for: today)!.start
    }

    private var weekOffsets: ClosedRange<Int> {
        let earliest = completedDates.min() ?? today
        let firstWeek = calendar.dateInterval(of: .weekOfYear, for: earliest)!.start
        let offset = calendar.dateComponents([.day], from: currentWeek, to: firstWeek).day! / 7
        return min(-52, offset)...52
    }

    private var completedDays: Set<Date> {
        Set(completedDates.map { calendar.startOfDay(for: $0) })
    }

    private func weekStart(_ offset: Int) -> Date {
        calendar.date(byAdding: .weekOfYear, value: offset, to: currentWeek)!
    }

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(weekOffsets, id: \.self) { offset in
                    HStack(spacing: 0) {
                        ForEach(0..<7) { day in
                            let date = calendar.date(byAdding: .day, value: day, to: weekStart(offset))!
                            dayButton(date)
                        }
                    }
                    .containerRelativeFrame(.horizontal)
                    .id(offset)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $visibleWeek)
        .scrollIndicators(.hidden)
        .frame(height: weekHeight)
        .accessibilityIdentifier("home.calendar.weeks")
        .onChange(of: currentWeek) {
            visibleWeek = 0
        }
    }

    private func dayButton(_ date: Date) -> some View {
        let selected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let completed = completedDays.contains(calendar.startOfDay(for: date))

        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                selectedDate = calendar.startOfDay(for: date)
            }
        } label: {
            VStack(spacing: 8) {
                Text(date.formatted(.dateTime.weekday(.narrow)))
                    .font(.caption2.weight(isToday ? .semibold : .regular))
                Text(verbatim: String(calendar.component(.day, from: date)))
                    .font(.body.weight(isToday ? .bold : .regular))
                    .monospacedDigit()
                Circle()
                    .fill(isToday ? Color.primary : Color.secondary)
                    .frame(width: 4, height: 4)
                    .opacity(completed ? 1 : 0)
            }
            .foregroundStyle(isToday ? Color.primary : Color.secondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background {
                if selected {
                    Capsule().strokeBorder(Color.primary.opacity(0.3), lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 3)
        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
        .accessibilityValue(completed ? String(localized: "Reflection completed") : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

#Preview {
    HomeCalendarView(selectedDate: .constant(.now), today: .now, completedDates: [.now])
        .padding(28)
}
