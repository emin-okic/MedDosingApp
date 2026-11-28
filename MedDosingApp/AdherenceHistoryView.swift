import SwiftUI

// MARK: - Adherence Record Model

struct DailyAdherenceRecord: Identifiable {
    let date: Date
    let scheduledDoses: [ScheduledDose]
    let takenLogs: [DoseLog]

    var id: Date { date }

    var scheduledCount: Int { scheduledDoses.count }
    var takenCount: Int { takenLogs.count }

    var percentage: Int {
        guard scheduledCount > 0 else { return 0 }
        return min(100, Int((Double(takenCount) / Double(scheduledCount) * 100).rounded()))
    }

    var isPerfect: Bool {
        scheduledCount > 0 && takenCount >= scheduledCount
    }

    var isPartial: Bool {
        scheduledCount > 0 && takenCount > 0 && takenCount < scheduledCount
    }

    var isMissed: Bool {
        let isPast = Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: .now)
        return isPast && scheduledCount > 0 && takenCount == 0
    }

    var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }

    var isYesterday: Bool {
        Calendar.current.isDateInYesterday(date)
    }

    var formattedDayTitle: String {
        if isToday {
            return "Today"
        } else if isYesterday {
            return "Yesterday"
        } else {
            return date.formatted(.dateTime.weekday(.wide))
        }
    }

    var formattedDateString: String {
        date.formatted(.dateTime.month(.abbreviated).day())
    }
}

#Preview {
    AdherenceHistorySheet(
        medications: .constant([
            Medication(
                id: UUID(),
                name: "Oral Contraceptive",
                days: Set(Weekday.allCases),
                times: [.morning],
                monthlyCost: 0.0
            ),
            Medication(
                id: UUID(),
                name: "Blood Pressure Med",
                days: Set(Weekday.allCases),
                times: [.morning, .night],
                monthlyCost: 15.0
            )
        ]),
        doseLogs: .constant([])
    )
}

// MARK: - Adherence Streak Calculator

enum AdherenceStreakCalculator {
    /// Computes consecutive days with 100% adherence leading up to today (or through yesterday if today is still in progress).
    static func currentStreak(
        medications: [Medication],
        doseLogs: [DoseLog],
        filterMedicationId: UUID? = nil
    ) -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)

        // Check if today is 100% complete
        let todayScheduled = scheduledDoses(on: today, medications: medications, filterMedicationId: filterMedicationId)
        let todayTaken = takenDoses(on: today, doseLogs: doseLogs, filterMedicationId: filterMedicationId)
        let isTodayPerfect = !todayScheduled.isEmpty && todayTaken.count >= todayScheduled.count

        // Determine starting check date
        var streak = 0
        var checkDate = today

        if isTodayPerfect {
            streak += 1
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: checkDate) else { return streak }
            checkDate = yesterday
        } else {
            // Today is either in-progress or empty; check if yesterday was perfect
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: checkDate) else { return 0 }
            checkDate = yesterday
        }

        // Walk backwards through past days
        while true {
            let scheduled = scheduledDoses(on: checkDate, medications: medications, filterMedicationId: filterMedicationId)
            if scheduled.isEmpty {
                // If no meds were scheduled on this day, skip without breaking the streak
                guard let previousDay = calendar.date(byAdding: .day, value: -1, to: checkDate) else { break }
                checkDate = previousDay
                // Stop searching after 180 days to avoid infinite loops
                if let diff = calendar.dateComponents([.day], from: checkDate, to: today).day, diff > 180 {
                    break
                }
                continue
            }

            let taken = takenDoses(on: checkDate, doseLogs: doseLogs, filterMedicationId: filterMedicationId)
            if taken.count >= scheduled.count {
                streak += 1
                guard let previousDay = calendar.date(byAdding: .day, value: -1, to: checkDate) else { break }
                checkDate = previousDay
            } else {
                break
            }

            if let diff = calendar.dateComponents([.day], from: checkDate, to: today).day, diff > 180 {
                break
            }
        }

        return streak
    }

    /// Computes the longest 100% adherence streak over the past 90 days.
    static func longestStreak(
        medications: [Medication],
        doseLogs: [DoseLog],
        filterMedicationId: UUID? = nil
    ) -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var maxStreak = 0
        var runningStreak = 0

        for dayOffset in (0...90).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            let scheduled = scheduledDoses(on: date, medications: medications, filterMedicationId: filterMedicationId)
            guard !scheduled.isEmpty else { continue }

            let taken = takenDoses(on: date, doseLogs: doseLogs, filterMedicationId: filterMedicationId)
            if taken.count >= scheduled.count {
                runningStreak += 1
                if runningStreak > maxStreak {
                    maxStreak = runningStreak
                }
            } else {
                runningStreak = 0
            }
        }

        return max(maxStreak, currentStreak(medications: medications, doseLogs: doseLogs, filterMedicationId: filterMedicationId))
    }

    /// Computes multi-day records for the specified number of days going back from today.
    static func historyRecords(
        days: Int,
        medications: [Medication],
        doseLogs: [DoseLog],
        filterMedicationId: UUID? = nil
    ) -> [DailyAdherenceRecord] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var records: [DailyAdherenceRecord] = []

        for offset in 0..<days {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { continue }
            let scheduled = scheduledDoses(on: date, medications: medications, filterMedicationId: filterMedicationId)
            let taken = takenDoses(on: date, doseLogs: doseLogs, filterMedicationId: filterMedicationId)

            records.append(
                DailyAdherenceRecord(
                    date: date,
                    scheduledDoses: scheduled,
                    takenLogs: taken
                )
            )
        }

        return records
    }

    /// Computes overall adherence percentage over a given day count.
    static func adherenceRate(
        days: Int,
        medications: [Medication],
        doseLogs: [DoseLog],
        filterMedicationId: UUID? = nil
    ) -> Int {
        let records = historyRecords(days: days, medications: medications, doseLogs: doseLogs, filterMedicationId: filterMedicationId)
        let totalScheduled = records.reduce(0) { $0 + $1.scheduledCount }
        guard totalScheduled > 0 else { return 0 }
        let totalTaken = records.reduce(0) { $0 + $1.takenCount }
        return min(100, Int((Double(totalTaken) / Double(totalScheduled) * 100).rounded()))
    }

    private static func scheduledDoses(
        on date: Date,
        medications: [Medication],
        filterMedicationId: UUID?
    ) -> [ScheduledDose] {
        let weekday = Weekday.from(date: date)
        let meds = medications.filter { med in
            (filterMedicationId == nil || med.id == filterMedicationId) && med.days.contains(weekday)
        }
        return meds.flatMap { med in
            med.times.map { ScheduledDose(medication: med, time: $0) }
        }.sorted { $0.time.sortOrder < $1.time.sortOrder }
    }

    private static func takenDoses(
        on date: Date,
        doseLogs: [DoseLog],
        filterMedicationId: UUID?
    ) -> [DoseLog] {
        let calendar = Calendar.current
        return doseLogs.filter { log in
            (filterMedicationId == nil || log.medicationID == filterMedicationId) &&
            calendar.isDate(log.takenAt, inSameDayAs: date)
        }
    }
}

// MARK: - Adherence History Sheet View

struct AdherenceHistorySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var medications: [Medication]
    @Binding var doseLogs: [DoseLog]

    @State private var selectedRangeDays: Int = 14
    @State private var selectedMedicationFilter: UUID? = nil

    private let calendar = Calendar.current

    private var currentStreak: Int {
        AdherenceStreakCalculator.currentStreak(
            medications: medications,
            doseLogs: doseLogs,
            filterMedicationId: selectedMedicationFilter
        )
    }

    private var longestStreak: Int {
        AdherenceStreakCalculator.longestStreak(
            medications: medications,
            doseLogs: doseLogs,
            filterMedicationId: selectedMedicationFilter
        )
    }

    private var adherenceRate: Int {
        AdherenceStreakCalculator.adherenceRate(
            days: selectedRangeDays,
            medications: medications,
            doseLogs: doseLogs,
            filterMedicationId: selectedMedicationFilter
        )
    }

    private var historyRecords: [DailyAdherenceRecord] {
        AdherenceStreakCalculator.historyRecords(
            days: selectedRangeDays,
            medications: medications,
            doseLogs: doseLogs,
            filterMedicationId: selectedMedicationFilter
        )
    }

    private var totalDosesTakenInPeriod: Int {
        historyRecords.reduce(0) { $0 + $1.takenCount }
    }

    private var perfectDaysInPeriod: Int {
        historyRecords.filter { $0.isPerfect }.count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        // Medication Filter (especially helpful for birth control or multi-pill tracking)
                        if medications.count > 1 {
                            medicationFilterPicker
                        }

                        // Hero Streak Card
                        streakHeroCard

                        // Metrics Grid
                        metricsGrid

                        // Multi-Day Pill Chain / Blister Pack Tracker
                        blisterPackVisualTracker

                        // Range Selector (7, 14, 30 days)
                        rangeSelectorBar

                        // Day-by-Day Adherence Timeline
                        timelineSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Medication Streaks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                }
            }
        }
        .tint(.mint)
        .preferredColorScheme(.dark)
    }

    // MARK: - Medication Filter Picker

    private var medicationFilterPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(
                    title: "All Medications",
                    isSelected: selectedMedicationFilter == nil,
                    action: { selectedMedicationFilter = nil }
                )

                ForEach(medications) { med in
                    FilterChip(
                        title: med.name,
                        isSelected: selectedMedicationFilter == med.id,
                        action: { selectedMedicationFilter = med.id }
                    )
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Streak Hero Card

    private var streakHeroCard: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 16) {
                // Large Flame / Badge Icon
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.orange.opacity(0.25), Color.mint.opacity(0.15)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 68, height: 68)
                        .overlay(
                            Circle()
                                .stroke(currentStreak > 0 ? Color.orange.opacity(0.6) : Color.white.opacity(0.12), lineWidth: 2)
                        )

                    Image(systemName: currentStreak > 0 ? "flame.fill" : "sparkles")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(
                            currentStreak > 0
                                ? LinearGradient(colors: [.yellow, .orange, .red], startPoint: .top, endPoint: .bottom)
                                : LinearGradient(colors: [.mint, .white], startPoint: .top, endPoint: .bottom)
                        )
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(currentStreak)")
                            .font(.system(size: 38, weight: .black, design: .rounded))
                            .foregroundStyle(.white)

                        Text(currentStreak == 1 ? "DAY STREAK" : "DAYS IN A ROW")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(.orange)
                    }

                    Text("100% Med Adherence")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }

                Spacer()
            }

            // Streak Motivational Status Banner
            HStack(spacing: 8) {
                Image(systemName: streakStatusIcon)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.mint)

                Text(streakStatusDescription)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.95))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.09), Color.white.opacity(0.04)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(currentStreak > 0 ? Color.orange.opacity(0.3) : Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var streakStatusIcon: String {
        let todayScheduled = AdherenceStreakCalculator.historyRecords(
            days: 1,
            medications: medications,
            doseLogs: doseLogs,
            filterMedicationId: selectedMedicationFilter
        ).first
        if let today = todayScheduled, today.isPerfect {
            return "checkmark.seal.fill"
        } else if currentStreak > 0 {
            return "bolt.fill"
        } else {
            return "target"
        }
    }

    private var streakStatusDescription: String {
        let todayRecord = AdherenceStreakCalculator.historyRecords(
            days: 1,
            medications: medications,
            doseLogs: doseLogs,
            filterMedicationId: selectedMedicationFilter
        ).first

        if let today = todayRecord {
            if today.isPerfect {
                if currentStreak >= 2 {
                    return "\(currentStreak) days in a row at 100%! You're keeping your health right on track."
                } else {
                    return "100% adherence today! Great start to your new streak."
                }
            } else if today.scheduledCount > 0 {
                let remaining = today.scheduledCount - today.takenCount
                if currentStreak > 0 {
                    return "Take your remaining \(remaining) dose\(remaining == 1 ? "" : "s") today to extend your streak to \(currentStreak + 1) days!"
                } else {
                    return "Log your \(remaining) remaining dose\(remaining == 1 ? "" : "s") today to start a 100% adherence streak!"
                }
            }
        }

        if currentStreak >= 2 {
            return "\(currentStreak) consecutive days of taking 100% of your prescribed medications!"
        } else {
            return "Take all your prescribed doses every day to build your healthy routine."
        }
    }

    // MARK: - Metrics Grid

    private var metricsGrid: some View {
        HStack(spacing: 12) {
            MetricCard(
                icon: "trophy.fill",
                iconColor: .yellow,
                value: "\(longestStreak)d",
                label: "Best Streak"
            )

            MetricCard(
                icon: "chart.line.uptrend.xyaxis",
                iconColor: .mint,
                value: "\(adherenceRate)%",
                label: "\(selectedRangeDays)-Day Rate"
            )

            MetricCard(
                icon: "checkmark.circle.fill",
                iconColor: .cyan,
                value: "\(perfectDaysInPeriod)/\(selectedRangeDays)",
                label: "Perfect Days"
            )

            MetricCard(
                icon: "pills.fill",
                iconColor: .teal,
                value: "\(totalDosesTakenInPeriod)",
                label: "Pills Logged"
            )
        }
    }

    // MARK: - Blister Pack / Pill Chain Visual Tracker

    private var blisterPackVisualTracker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recent Adherence Chain")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)

                Spacer()

                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.mint)
                        .frame(width: 8, height: 8)
                    Text("100% Day")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }

            // Blister pack 7-day row
            let recentDays = Array(historyRecords.prefix(7).reversed())
            HStack(spacing: 0) {
                ForEach(Array(recentDays.enumerated()), id: \.element.id) { index, record in
                    VStack(spacing: 8) {
                        Text(record.date.formatted(.dateTime.weekday(.narrow)))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(record.isToday ? Color.mint : .white.opacity(0.6))

                        ZStack {
                            Circle()
                                .fill(blisterBackgroundColor(for: record))
                                .frame(width: 38, height: 38)
                                .overlay(
                                    Circle()
                                        .stroke(blisterBorderColor(for: record), lineWidth: record.isToday ? 2 : 1)
                                )

                            if record.isPerfect {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 14, weight: .heavy))
                                    .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                            } else if record.isPartial {
                                Text("\(record.takenCount)/\(record.scheduledCount)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.orange)
                            } else if record.isMissed {
                                Image(systemName: "xmark")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.red.opacity(0.8))
                            } else if record.scheduledCount == 0 {
                                Circle()
                                    .fill(Color.white.opacity(0.15))
                                    .frame(width: 6, height: 6)
                            } else {
                                // Today pending
                                Circle()
                                    .stroke(Color.mint.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
                                    .frame(width: 24, height: 24)
                            }
                        }

                        Text(record.date.formatted(.dateTime.day()))
                            .font(.system(size: 12, weight: record.isToday ? .bold : .medium))
                            .foregroundStyle(record.isToday ? Color.mint : .white.opacity(0.9))
                    }
                    .frame(maxWidth: .infinity)

                    // Connecting chain line between days
                    if index < recentDays.count - 1 {
                        let nextRecord = recentDays[index + 1]
                        let isConnectedStreak = record.isPerfect && nextRecord.isPerfect
                        Rectangle()
                            .fill(isConnectedStreak ? Color.mint : Color.white.opacity(0.08))
                            .frame(height: 2)
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, 12)
                    }
                }
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 10)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
    }

    private func blisterBackgroundColor(for record: DailyAdherenceRecord) -> Color {
        if record.isPerfect {
            return Color.mint
        } else if record.isPartial {
            return Color.orange.opacity(0.18)
        } else if record.isMissed {
            return Color.red.opacity(0.15)
        } else {
            return Color.white.opacity(0.06)
        }
    }

    private func blisterBorderColor(for record: DailyAdherenceRecord) -> Color {
        if record.isPerfect {
            return Color.mint
        } else if record.isToday {
            return Color.mint
        } else if record.isPartial {
            return Color.orange.opacity(0.5)
        } else if record.isMissed {
            return Color.red.opacity(0.4)
        } else {
            return Color.white.opacity(0.1)
        }
    }

    // MARK: - Range Selector Bar

    private var rangeSelectorBar: some View {
        HStack(spacing: 8) {
            rangeOptionButton(title: "Last 7 Days", days: 7)
            rangeOptionButton(title: "Last 14 Days", days: 14)
            rangeOptionButton(title: "Last 30 Days", days: 30)
        }
        .padding(4)
        .background(Color.white.opacity(0.05), in: Capsule())
    }

    private func rangeOptionButton(title: String, days: Int) -> some View {
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                selectedRangeDays = days
            }
        } label: {
            Text(title)
                .font(.caption.weight(selectedRangeDays == days ? .bold : .medium))
                .foregroundStyle(selectedRangeDays == days ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white.opacity(0.75))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    Group {
                        if selectedRangeDays == days {
                            Capsule().fill(Color.mint)
                        } else {
                            Color.clear
                        }
                    }
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Day-by-Day Timeline Section

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Day-by-Day History")
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            ForEach(historyRecords) { record in
                dayHistoryCard(record)
            }
        }
    }

    private func dayHistoryCard(_ record: DailyAdherenceRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header: Date & Status Badge
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(record.formattedDayTitle)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)

                        if record.isToday {
                            Text("(Today)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.mint)
                        } else if record.isYesterday {
                            Text("(Yesterday)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                    }

                    Text(record.date.formatted(.dateTime.month(.wide).day().year()))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.7))
                }

                Spacer()

                // Status Badge
                HStack(spacing: 5) {
                    if record.isPerfect {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                        Text("100% Perfect")
                            .font(.caption.weight(.bold))
                    } else if record.scheduledCount == 0 {
                        Text("No Meds Scheduled")
                            .font(.caption.weight(.medium))
                    } else if record.isPartial {
                        Image(systemName: "circle.dotted")
                            .font(.caption.weight(.bold))
                        Text("\(record.takenCount) of \(record.scheduledCount) taken")
                            .font(.caption.weight(.bold))
                    } else if record.isMissed {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.caption.weight(.bold))
                        Text("Missed")
                            .font(.caption.weight(.bold))
                    } else {
                        // Pending today
                        Text("\(record.takenCount) of \(record.scheduledCount) taken")
                            .font(.caption.weight(.semibold))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(badgeBackgroundColor(for: record), in: Capsule())
                .foregroundStyle(badgeForegroundColor(for: record))
            }

            // Doses List
            if record.scheduledDoses.isEmpty {
                Text("No medications were scheduled for this day.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 8) {
                    ForEach(record.scheduledDoses) { dose in
                        doseHistoryRow(dose: dose, on: record.date)
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(record.isToday ? Color.white.opacity(0.08) : Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(
                    record.isToday
                        ? Color.mint.opacity(0.4)
                        : (record.isPerfect ? Color.mint.opacity(0.18) : Color.white.opacity(0.07)),
                    lineWidth: 1
                )
        )
    }

    private func doseHistoryRow(dose: ScheduledDose, on date: Date) -> some View {
        let isTaken = doseLogs.contains {
            $0.medicationID == dose.medication.id &&
            $0.doseTime == dose.time &&
            calendar.isDate($0.takenAt, inSameDayAs: date)
        }

        return Button {
            toggleDose(dose: dose, on: date, currentlyTaken: isTaken)
        } label: {
            HStack(spacing: 12) {
                // Circle checkbox
                ZStack {
                    Circle()
                        .fill(isTaken ? Color.mint : Color.white.opacity(0.08))
                        .frame(width: 26, height: 26)

                    if isTaken {
                        Image(systemName: "checkmark")
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(dose.medication.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isTaken ? .white.opacity(0.6) : .white)
                        .strikethrough(isTaken, color: .white.opacity(0.5))

                    HStack(spacing: 4) {
                        Image(systemName: dose.time.symbol)
                            .font(.system(size: 9))
                        Text("\(dose.time.title) · \(dose.time.displayTime)")
                            .font(.caption2.weight(.medium))
                    }
                    .foregroundStyle(.white.opacity(0.6))
                }

                Spacer()

                Text(isTaken ? "Logged" : "Not Logged")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(isTaken ? .mint : .white.opacity(0.45))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(isTaken ? Color.mint.opacity(0.15) : Color.white.opacity(0.05), in: Capsule())
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 10)
            .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(dose.medication.name), \(dose.time.title), \(isTaken ? "Taken" : "Not taken")")
    }

    private func toggleDose(dose: ScheduledDose, on date: Date, currentlyTaken: Bool) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
            if currentlyTaken {
                doseLogs.removeAll {
                    $0.medicationID == dose.medication.id &&
                    $0.doseTime == dose.time &&
                    calendar.isDate($0.takenAt, inSameDayAs: date)
                }
            } else {
                let logDate: Date
                if calendar.isDateInToday(date) {
                    logDate = Date.now
                } else {
                    var components = calendar.dateComponents([.year, .month, .day], from: date)
                    components.hour = dose.time.hour
                    components.minute = dose.time.minute
                    logDate = calendar.date(from: components) ?? date
                }

                doseLogs.append(
                    DoseLog(
                        id: UUID(),
                        medicationID: dose.medication.id,
                        doseTime: dose.time,
                        takenAt: logDate
                    )
                )
            }
        }
    }

    private func badgeBackgroundColor(for record: DailyAdherenceRecord) -> Color {
        if record.isPerfect {
            return Color.mint.opacity(0.2)
        } else if record.isPartial {
            return Color.orange.opacity(0.2)
        } else if record.isMissed {
            return Color.red.opacity(0.2)
        } else {
            return Color.white.opacity(0.08)
        }
    }

    private func badgeForegroundColor(for record: DailyAdherenceRecord) -> Color {
        if record.isPerfect {
            return Color.mint
        } else if record.isPartial {
            return Color.orange
        } else if record.isMissed {
            return Color.red.opacity(0.9)
        } else {
            return Color.white.opacity(0.7)
        }
    }
}

// MARK: - Filter Chip

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.mint : Color.white.opacity(0.08))
                )
                .overlay(
                    Capsule()
                        .stroke(isSelected ? Color.mint : Color.white.opacity(0.12), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Metric Card

private struct MetricCard: View {
    let icon: String
    let iconColor: Color
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundStyle(iconColor)

            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(label)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 4)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
}
