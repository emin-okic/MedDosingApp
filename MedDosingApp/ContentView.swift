import SwiftUI
import UserNotifications

enum DayAdherenceStatus {
    case noneScheduled
    case complete
    case partial
    case noneTaken
    case upcoming
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var medications: [Medication] = MedicationStore.load([Medication].self, key: "medications")
    @State private var doseLogs: [DoseLog] = MedicationStore.load([DoseLog].self, key: "doseLogs")
    @State private var manualDoseEntries: [ManualDoseEntry] = MedicationStore.load([ManualDoseEntry].self, key: "manualDoseEntries")
    @State private var notificationStatus = ""
    @State private var selectedMedication: Medication?
    @State private var isShowingMedicationsList = false
    @State private var isShowingManualDoseEntry = false
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: .now)
    @State private var isShowingMonthPicker = false
    @State private var isShowingAdherenceHistory = false
    @State private var isShowingInsurancePlans = false
    @State private var isShowingProviderFinder = false
    @State private var activeInsurancePlan: InsurancePlan? = InsurancePlanStore.getActivePlan()
    @State private var selectedInsightPage = 0

    private var isInsightRotationPaused: Bool {
        scenePhase != .active ||
        selectedMedication != nil ||
        isShowingMedicationsList ||
        isShowingMonthPicker ||
        isShowingAdherenceHistory ||
        isShowingInsurancePlans ||
        isShowingProviderFinder ||
        isShowingManualDoseEntry
    }

    private var insightRotationTrigger: String {
        "\(selectedInsightPage)-\(isInsightRotationPaused)"
    }

    private var selectedDayDoses: [ScheduledDose] {
        let weekday = Weekday.from(date: selectedDate)
        return medications.flatMap { medication in
            guard medication.days.contains(weekday) else { return [ScheduledDose]() }
            return medication.times.map { ScheduledDose(medication: medication, time: $0) }
        }
        .sorted { $0.time.sortOrder < $1.time.sortOrder }
    }

    private var selectedManualDoseEntries: [ManualDoseEntry] {
        manualDoseEntries.filter { Calendar.current.isDate($0.scheduledFor, inSameDayAs: selectedDate) }
    }

    private var selectedDoseCount: Int {
        selectedDayDoses.count + selectedManualDoseEntries.count
    }

    private var takenForSelectedDateCount: Int {
        let scheduledTakenCount = selectedDayDoses.filter { dose in
            doseLogs.contains {
                $0.medicationID == dose.medication.id &&
                $0.doseTime == dose.time &&
                Calendar.current.isDate($0.takenAt, inSameDayAs: selectedDate)
            }
        }.count
        return scheduledTakenCount + selectedManualDoseEntries.filter(\.isTaken).count
    }

    private var adherencePercentage: Int {
        guard !selectedDayDoses.isEmpty else { return 0 }
        return Int((Double(takenForSelectedDateCount) / Double(selectedDayDoses.count) * 100).rounded())
    }

    private var daysInSelectedMonth: [Date] {
        let calendar = Calendar.current
        guard let monthInterval = calendar.dateInterval(of: .month, for: selectedDate) else { return [] }
        var dates: [Date] = []
        var currentDate = monthInterval.start
        while currentDate < monthInterval.end {
            dates.append(currentDate)
            guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else { break }
            currentDate = nextDate
        }
        return dates
    }

    private var monthlyAdherenceData: (percentage: Int, subtitle: String) {
        let calendar = Calendar.current
        let year = calendar.component(.year, from: selectedDate)
        let month = calendar.component(.month, from: selectedDate)

        guard let startOfMonth = calendar.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = calendar.range(of: .day, in: .month, for: startOfMonth) else {
            return (0, "No data available")
        }

        let logsInMonth = doseLogs.filter {
            let comp = calendar.dateComponents([.year, .month], from: $0.takenAt)
            return comp.year == year && comp.month == month
        }

        let startOfToday = calendar.startOfDay(for: .now)
        var totalScheduled = 0

        for day in range {
            guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day)) else { continue }
            let isFutureMonth = startOfMonth > startOfToday
            if !isFutureMonth && calendar.startOfDay(for: date) > startOfToday {
                continue
            }
            let weekday = Weekday.from(date: date)
            let dailyScheduled = medications.filter { $0.days.contains(weekday) }.reduce(0) { $0 + $1.times.count }
            totalScheduled += dailyScheduled
        }

        guard totalScheduled > 0 else {
            return (0, "No doses scheduled this month")
        }

        let pct = min(100, Int((Double(logsInMonth.count) / Double(totalScheduled) * 100).rounded()))
        let subtitle = "\(logsInMonth.count) of \(totalScheduled) doses logged"
        return (pct, subtitle)
    }

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.08, blue: 0.12)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 10) {
                if !notificationStatus.isEmpty {
                    Text(notificationStatus)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.mint)
                        .transition(.opacity)
                }
                dateNavigator
                insightsPager
                scheduleSection
                bottomActionButtons
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 10)
        }
        .tint(.mint)
        .preferredColorScheme(.dark)
        .onChange(of: medications) { _, newValue in
            MedicationStore.save(newValue, key: "medications")
        }
        .onChange(of: doseLogs) { _, newValue in
            MedicationStore.save(newValue, key: "doseLogs")
        }
        .onChange(of: manualDoseEntries) { _, newValue in
            MedicationStore.save(newValue, key: "manualDoseEntries")
        }
        .sheet(isPresented: $isShowingManualDoseEntry) {
            ManualDoseEntrySheet(scheduledFor: selectedDate, medications: medications) { entry in
                manualDoseEntries.append(entry)
            }
            .preferredColorScheme(.dark)
        }
        .sheet(item: $selectedMedication) { medication in
            MedicationEditorView(
                medication: medication,
                onSave: updateMedication,
                onDelete: deleteMedication
            )
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isShowingMedicationsList) {
            MedicationsManagementView(
                medications: $medications,
                onAddMedication: addMedication,
                onUpdateMedication: updateMedication,
                onDeleteMedication: deleteMedication
            )
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isShowingMonthPicker) {
            MonthYearPickerSheet(
                selectedDate: $selectedDate,
                doseLogs: doseLogs,
                medications: medications
            )
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isShowingAdherenceHistory) {
            AdherenceHistorySheet(
                medications: $medications,
                doseLogs: $doseLogs
            )
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isShowingInsurancePlans) {
            InsurancePlansManagementView(medications: $medications)
                .preferredColorScheme(.dark)
                .onDisappear {
                    activeInsurancePlan = InsurancePlanStore.getActivePlan()
                }
        }
        .sheet(isPresented: $isShowingProviderFinder) {
            ProviderFinderView()
        }
        .onAppear {
            activeInsurancePlan = InsurancePlanStore.getActivePlan()
        }
        .task(id: insightRotationTrigger) {
            guard !isInsightRotationPaused else { return }
            do {
                try await Task.sleep(for: .seconds(3.8))
            } catch {
                return
            }
            guard !Task.isCancelled, !isInsightRotationPaused else { return }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                selectedInsightPage = (selectedInsightPage + 1) % 3
            }
        }
    }

    private var dateNavigator: some View {
        VStack(spacing: 8) {
            // Month & Year Header (EveryDollar style)
            HStack {
                Button {
                    changeMonth(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.mint)
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.08), in: Circle())
                }
                .accessibilityLabel("Previous month")

                Spacer()

                Button {
                    isShowingMonthPicker = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                            .font(.caption)
                            .foregroundStyle(.mint)
                        Text(selectedDate.formatted(.dateTime.month(.wide).year()))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Image(systemName: "chevron.down")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.mint)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.08), in: Capsule())
                    .overlay(
                        Capsule()
                            .stroke(.white.opacity(0.12), lineWidth: 1)
                    )
                }
                .accessibilityLabel("Switch month and year, currently \(selectedDate.formatted(.dateTime.month(.wide).year()))")

                Spacer()

                Button {
                    changeMonth(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.mint)
                        .frame(width: 32, height: 32)
                        .background(.white.opacity(0.08), in: Circle())
                }
                .accessibilityLabel("Next month")
            }

            // Day Stepper & Horizontal Day Strip
            HStack(spacing: 8) {
                Button {
                    changeDay(by: -1)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 26, height: 52)
                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .accessibilityLabel("Previous day")

                ScrollViewReader { proxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(daysInSelectedMonth, id: \.self) { date in
                                let isSelected = Calendar.current.isDate(date, inSameDayAs: selectedDate)
                                let isToday = Calendar.current.isDateInToday(date)
                                let status = adherenceStatus(for: date)

                                Button {
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                        selectedDate = Calendar.current.startOfDay(for: date)
                                    }
                                } label: {
                                    VStack(spacing: 3) {
                                        Text(date.formatted(.dateTime.weekday(.narrow)))
                                            .font(.system(size: 10, weight: .semibold))
                                            .foregroundStyle(isSelected ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white.opacity(0.6))

                                        Text(date.formatted(.dateTime.day()))
                                            .font(.system(size: 14, weight: isSelected ? .bold : .semibold))
                                            .foregroundStyle(isSelected ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white)

                                        Circle()
                                            .fill(statusColor(for: status, isSelected: isSelected))
                                            .frame(width: 4, height: 4)
                                            .opacity(status == .noneScheduled ? 0 : 1)
                                    }
                                    .frame(width: 40, height: 52)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(isSelected ? Color.mint : (isToday ? Color.white.opacity(0.12) : Color.white.opacity(0.05)))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(isToday && !isSelected ? Color.mint.opacity(0.6) : Color.white.opacity(0.06), lineWidth: isToday && !isSelected ? 1.5 : 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .id(Calendar.current.startOfDay(for: date))
                                .accessibilityLabel("\(date.formatted(.dateTime.weekday(.wide).month().day())), \(isSelected ? "Selected" : "")")
                            }
                        }
                        .padding(.horizontal, 2)
                    }
                    .onAppear {
                        proxy.scrollTo(Calendar.current.startOfDay(for: selectedDate), anchor: .center)
                    }
                    .onChange(of: selectedDate) { _, newDate in
                        withAnimation {
                            proxy.scrollTo(Calendar.current.startOfDay(for: newDate), anchor: .center)
                        }
                    }
                }

                Button {
                    changeDay(by: 1)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 26, height: 52)
                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .accessibilityLabel("Next day")
            }
        }
        .padding(10)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var insightsPager: some View {
        VStack(spacing: 6) {
            TabView(selection: $selectedInsightPage) {
                monthlyAdherenceBanner
                    .padding(.horizontal, 1)
                    .padding(.vertical, 1)
                    .tag(0)

                progressCard
                    .padding(.horizontal, 1)
                    .padding(.vertical, 1)
                    .tag(1)

                upcomingRefillsCard
                    .padding(.horizontal, 1)
                    .padding(.vertical, 1)
                    .tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 118)

            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { page in
                    Button {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                            selectedInsightPage = page
                        }
                    } label: {
                        Capsule()
                            .fill(page == selectedInsightPage ? Color.mint : Color.white.opacity(0.25))
                            .frame(width: page == selectedInsightPage ? 18 : 6, height: 5)
                            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: selectedInsightPage)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Show insight card \(page + 1) of 3")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Dashboard insight page \(selectedInsightPage + 1) of 3")
            .accessibilityHint("Automatically rotates every few seconds. Swipe or tap indicators to switch between monthly adherence, daily progress, and upcoming refills.")
        }
    }

    private var monthlyAdherenceBanner: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.12), lineWidth: 8)
                    .frame(width: 72, height: 72)

                Circle()
                    .trim(from: 0, to: CGFloat(monthlyAdherenceData.percentage) / 100)
                    .stroke(
                        Color.mint,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 72, height: 72)

                VStack(spacing: 0) {
                    Text("\(monthlyAdherenceData.percentage)%")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("adherence")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("\(selectedDate.formatted(.dateTime.month(.wide))) Adherence")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)

                Text(monthlyAdherenceData.subtitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))

                if Calendar.current.isDateInToday(selectedDate) {
                    Text("Keep building your consistency")
                        .font(.caption2)
                        .foregroundStyle(.mint)
                        .lineLimit(1)
                } else {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                            selectedDate = Calendar.current.startOfDay(for: .now)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.caption2.weight(.bold))
                            Text("Today")
                                .font(.caption2.weight(.bold))
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.mint.opacity(0.2), in: Capsule())
                        .overlay(Capsule().stroke(Color.mint.opacity(0.4), lineWidth: 1))
                        .foregroundStyle(Color.mint)
                    }
                    .accessibilityLabel("Jump back to today")
                }
            }

            Spacer(minLength: 0)

            Image(systemName: "calendar")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.4))
                .padding(.trailing, 2)
        }
        .contentShape(Rectangle())
        .padding(16)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var progressCard: some View {
        Button {
            isShowingAdherenceHistory = true
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.12), lineWidth: 8)
                        .frame(width: 72, height: 72)

                    Circle()
                        .trim(from: 0, to: CGFloat(adherencePercentage) / 100)
                        .stroke(
                            Color.mint,
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 72, height: 72)
                        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: adherencePercentage)

                    VStack(spacing: 0) {
                        Text("\(adherencePercentage)%")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Text("done")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(progressCardTitle)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)

                        let streak = AdherenceStreakCalculator.currentStreak(medications: medications, doseLogs: doseLogs)
                        if streak > 0 {
                            HStack(spacing: 3) {
                                Image(systemName: "flame.fill")
                                    .font(.system(size: 10, weight: .bold))
                                Text("\(streak)d")
                                    .font(.system(size: 10, weight: .heavy))
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.orange.opacity(0.25), in: Capsule())
                            .overlay(Capsule().stroke(Color.orange.opacity(0.5), lineWidth: 1))
                            .foregroundStyle(.orange)
                        }
                    }

                    Text("\(takenForSelectedDateCount) of \(selectedDayDoses.count) doses logged")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.9))

                    Text(progressEncouragement)
                        .font(.caption2)
                        .foregroundStyle(.mint)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.4))
                    .padding(.trailing, 2)
            }
            .contentShape(Rectangle())
            .padding(16)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(CardPressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(progressCardTitle), \(adherencePercentage)% completed")
        .accessibilityHint("Double tap to view stats and multi-day history")
    }

    private var progressCardTitle: String {
        if Calendar.current.isDateInToday(selectedDate) {
            return "Today's Progress"
        } else if Calendar.current.isDateInYesterday(selectedDate) {
            return "Yesterday's Progress"
        } else if Calendar.current.isDateInTomorrow(selectedDate) {
            return "Tomorrow's Progress"
        } else {
            return "\(selectedDate.formatted(.dateTime.month(.abbreviated).day())) Progress"
        }
    }

    private var progressEncouragement: String {
        if selectedDayDoses.isEmpty { return "No doses scheduled for this day" }
        if takenForSelectedDateCount == selectedDayDoses.count {
            return Calendar.current.isDateInToday(selectedDate) ? "All done for today! Great job." : "All doses logged for this day!"
        }
        let remaining = selectedDayDoses.count - takenForSelectedDateCount
        let isPast = Calendar.current.startOfDay(for: selectedDate) < Calendar.current.startOfDay(for: .now)
        if isPast {
            return "\(remaining) \(remaining == 1 ? "dose was" : "doses were") missed or not logged"
        } else if Calendar.current.isDateInToday(selectedDate) {
            return "\(remaining) remaining today"
        } else {
            return "\(remaining) scheduled for this day"
        }
    }

    private var refillMedications: [Medication] {
        medications
            .filter { $0.nextRefillDate != nil }
            .sorted { ($0.nextRefillDate ?? .distantFuture) < ($1.nextRefillDate ?? .distantFuture) }
    }

    private var upcomingRefillsCard: some View {
        Button {
            if let firstRefill = refillMedications.first {
                selectedMedication = firstRefill
            } else {
                isShowingMedicationsList = true
            }
        } label: {
            Group {
                if refillMedications.isEmpty {
                    HStack(spacing: 16) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.mint)
                            .frame(width: 52, height: 52)
                            .background(.mint.opacity(0.15), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Upcoming Refills")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)

                            Text("Stay ahead of your next pickup")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.9))

                            HStack(spacing: 4) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.caption2)
                                Text("Tap to add a refill date")
                                    .font(.caption2)
                            }
                            .foregroundStyle(.mint)
                        }

                        Spacer(minLength: 0)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.4))
                            .padding(.trailing, 2)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Image(systemName: "calendar.badge.clock")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.mint)
                                .frame(width: 28, height: 28)
                                .background(.mint.opacity(0.15), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                            Text("Upcoming Refills")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)

                            if refillMedications.count > 2 {
                                Text("+\(refillMedications.count - 2) more")
                                    .font(.system(size: 10, weight: .bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.mint.opacity(0.2), in: Capsule())
                                    .foregroundStyle(.mint)
                            }

                            Spacer(minLength: 0)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.4))
                                .padding(.trailing, 2)
                        }

                        VStack(spacing: 4) {
                            ForEach(Array(refillMedications.prefix(2))) { medication in
                                refillRow(medication)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .contentShape(Rectangle())
            .padding(16)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(CardPressButtonStyle())
        .accessibilityLabel(refillMedications.isEmpty ? "Add refill dates" : "\(refillMedications.count) upcoming medication refills")
        .accessibilityHint("Double tap to manage medication refill dates")
    }

    private func refillRow(_ medication: Medication) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(refillColor(for: medication))
                .frame(width: 7, height: 7)

            Text(medication.name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: 8)

            if let date = medication.nextRefillDate {
                HStack(spacing: 4) {
                    Text(refillStatus(for: date))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(refillColor(for: medication))
                    Text("• \(date.formatted(.dateTime.month(.abbreviated).day()))")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func refillStatus(for date: Date) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let refillDay = calendar.startOfDay(for: date)
        let days = calendar.dateComponents([.day], from: today, to: refillDay).day ?? 0

        if days < 0 {
            let overdueDays = abs(days)
            return "Overdue \(overdueDays)d"
        } else if days == 0 {
            return "Due today"
        } else if days == 1 {
            return "Due tomorrow"
        } else {
            return "Due in \(days)d"
        }
    }

    private func refillColor(for medication: Medication) -> Color {
        guard let date = medication.nextRefillDate else { return .mint }
        let days = Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: .now),
            to: Calendar.current.startOfDay(for: date)
        ).day ?? 0
        return days <= 3 ? .orange : .mint
    }

    private var scheduleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(scheduleSectionTitle)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)

                if selectedDoseCount > 4 {
                    Text("\(selectedDoseCount) total")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.mint.opacity(0.18), in: Capsule())
                        .foregroundStyle(.mint)
                }

                Spacer()

                Text(Weekday.from(date: selectedDate).accessibilityName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.mint)

            }

            if selectedDoseCount == 0 {
                VStack(spacing: 8) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.title2)
                        .foregroundStyle(.mint)
                    Text("No doses scheduled for this day")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Add a one-time medication entry for this day.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))

                    addManualDoseButton
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 8) {
                        ForEach(selectedDayDoses) { dose in
                            doseRow(dose)
                        }
                        ForEach(selectedManualDoseEntries) { entry in
                            manualDoseRow(entry)
                        }

                        addManualDoseButton
                    }
                    .padding(.trailing, 2)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 1)
        )
    }

    private var addManualDoseButton: some View {
        Button {
            isShowingManualDoseEntry = true
        } label: {
            Label("Add one-time dose", systemImage: "plus.circle.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.mint)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(.mint.opacity(0.1), in: Capsule())
                .overlay(Capsule().stroke(.mint.opacity(0.3), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add one-time medication dose")
        .accessibilityHint("Choose an existing medication and add it to this day")
    }

    private var scheduleSectionTitle: String {
        if Calendar.current.isDateInToday(selectedDate) {
            return "Today's Schedule"
        } else if Calendar.current.isDateInYesterday(selectedDate) {
            return "Yesterday's Schedule"
        } else if Calendar.current.isDateInTomorrow(selectedDate) {
            return "Tomorrow's Schedule"
        } else {
            return "\(selectedDate.formatted(.dateTime.month(.abbreviated).day())) Schedule"
        }
    }

    private var bottomActionButtons: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            insurancePlansCard
            medicationsManagementCard
            providerFinderCard
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 2)
    }

    private var insurancePlansCard: some View {
        serviceActionButton(
            symbol: "shield.checkered",
            title: "Insurance",
            accessibilityLabel: activeInsurancePlan.map { "Insurance plan: \($0.planName)" } ?? "Manage insurance plans",
            accessibilityHint: "Double tap to open insurance plans management"
        ) {
            isShowingInsurancePlans = true
        }
    }

    private var medicationsManagementCard: some View {
        serviceActionButton(
            symbol: "pills.fill",
            title: "Medications",
            accessibilityLabel: "Manage medications, \(medications.count) active",
            accessibilityHint: "Double tap to open medication management"
        ) {
            isShowingMedicationsList = true
        }
    }

    private var providerFinderCard: some View {
        serviceActionButton(
            symbol: "stethoscope",
            title: "Find Care",
            accessibilityLabel: "Find nearby healthcare providers",
            accessibilityHint: "Double tap to search for providers by ZIP code"
        ) {
            isShowingProviderFinder = true
        }
    }

    private func serviceActionButton(
        symbol: String,
        title: String,
        accessibilityLabel: String,
        accessibilityHint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.mint.opacity(0.24), Color.mint.opacity(0.10)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 48, height: 48)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(Color.mint.opacity(0.32), lineWidth: 1)
                        )
                        .shadow(color: Color.mint.opacity(0.2), radius: 6, x: 0, y: 3)

                    Image(systemName: symbol)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(Color.mint)
                }

                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.11, green: 0.17, blue: 0.24),
                                Color(red: 0.06, green: 0.10, blue: 0.16)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.28),
                                Color.white.opacity(0.08),
                                Color.black.opacity(0.25)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.25
                    )
            )
            .aspectRatio(1.65, contentMode: .fit)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(SquareDepthButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
    }

    private func doseRow(_ dose: ScheduledDose) -> some View {
        let isTaken = doseLogs.contains {
            $0.medicationID == dose.medication.id &&
            $0.doseTime == dose.time &&
            Calendar.current.isDate($0.takenAt, inSameDayAs: selectedDate)
        }

        return Button {
            toggleDose(dose, currentlyTaken: isTaken)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(isTaken ? Color.mint : Color.white.opacity(0.1))
                        .frame(width: 30, height: 30)
                    if isTaken {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                    }
                }
                .accessibilityLabel(isTaken ? "Mark dose as not taken" : "Mark dose as taken")

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(dose.medication.name)
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(isTaken ? .white.opacity(0.55) : .white)
                            .strikethrough(isTaken, color: .white.opacity(0.55))
                            .lineLimit(1)

                        if dose.medication.isACAPreventive {
                            HStack(spacing: 3) {
                                Image(systemName: "shield.checkmark.fill")
                                    .font(.system(size: 8))
                                Text("$0 ACA")
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.mint.opacity(0.2), in: Capsule())
                            .foregroundStyle(.mint)
                        }
                    }

                    HStack(spacing: 5) {
                        Image(systemName: dose.time.symbol)
                            .font(.caption2)
                        Text("\(dose.time.title) • \(dose.time.displayTime)")
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(.white.opacity(0.75))
                }

                Spacer(minLength: 4)

                Button {
                    selectedMedication = dose.medication
                } label: {
                    Image(systemName: "pencil.circle")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.45))
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Edit \(dose.medication.name)")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(isTaken ? .white.opacity(0.04) : .white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isTaken ? .white.opacity(0.05) : .white.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func manualDoseRow(_ entry: ManualDoseEntry) -> some View {
        Button {
            toggleManualDose(entry)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(entry.isTaken ? Color.mint : Color.white.opacity(0.1))
                        .frame(width: 30, height: 30)
                    if entry.isTaken {
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                    }
                }
                .accessibilityLabel(entry.isTaken ? "Mark dose as not taken" : "Mark dose as taken")

                VStack(alignment: .leading, spacing: 3) {
                    Text(entry.name)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(entry.isTaken ? .white.opacity(0.55) : .white)
                        .strikethrough(entry.isTaken, color: .white.opacity(0.55))
                        .lineLimit(1)

                    HStack(spacing: 5) {
                        Image(systemName: entry.doseTime.symbol)
                            .font(.caption2)
                        Text("\(entry.doseTime.title) • One-time entry")
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(.white.opacity(0.75))
                }

                Spacer(minLength: 4)

                Image(systemName: "arrow.clockwise.circle")
                    .font(.caption)
                    .foregroundStyle(.mint.opacity(0.75))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(entry.isTaken ? .white.opacity(0.04) : .white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(entry.isTaken ? .white.opacity(0.05) : .mint.opacity(0.24), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.name), one-time medication entry")
        .accessibilityValue(entry.isTaken ? "Taken" : "Not taken")
        .accessibilityHint("Double tap to toggle taken status")
    }

    private func toggleManualDose(_ entry: ManualDoseEntry) {
        guard let index = manualDoseEntries.firstIndex(where: { $0.id == entry.id }) else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            manualDoseEntries[index].isTaken.toggle()
        }
    }

    private func toggleDose(_ dose: ScheduledDose, currentlyTaken: Bool) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
            if currentlyTaken {
                doseLogs.removeAll {
                    $0.medicationID == dose.medication.id &&
                    $0.doseTime == dose.time &&
                    Calendar.current.isDate($0.takenAt, inSameDayAs: selectedDate)
                }
            } else {
                let takenDate: Date
                if Calendar.current.isDateInToday(selectedDate) {
                    takenDate = Date.now
                } else {
                    var components = Calendar.current.dateComponents([.year, .month, .day], from: selectedDate)
                    components.hour = dose.time.hour
                    components.minute = dose.time.minute
                    takenDate = Calendar.current.date(from: components) ?? selectedDate
                }

                doseLogs.append(
                    DoseLog(
                        id: UUID(),
                        medicationID: dose.medication.id,
                        doseTime: dose.time,
                        takenAt: takenDate
                    )
                )
            }
        }
    }

    private func changeMonth(by offset: Int) {
        let calendar = Calendar.current
        guard let newDate = calendar.date(byAdding: .month, value: offset, to: selectedDate) else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            selectedDate = calendar.startOfDay(for: newDate)
        }
    }

    private func changeDay(by offset: Int) {
        let calendar = Calendar.current
        guard let newDate = calendar.date(byAdding: .day, value: offset, to: selectedDate) else { return }
        withAnimation(.easeInOut(duration: 0.2)) {
            selectedDate = calendar.startOfDay(for: newDate)
        }
    }

    private func adherenceStatus(for date: Date) -> DayAdherenceStatus {
        let weekday = Weekday.from(date: date)
        let scheduledDosesForDay = medications.filter { $0.days.contains(weekday) }.reduce(0) { $0 + $1.times.count }
        guard scheduledDosesForDay > 0 else { return .noneScheduled }

        let takenCount = doseLogs.filter { Calendar.current.isDate($0.takenAt, inSameDayAs: date) }.count

        if takenCount >= scheduledDosesForDay {
            return .complete
        } else if takenCount > 0 {
            return .partial
        } else {
            let startOfToday = Calendar.current.startOfDay(for: .now)
            let startOfTarget = Calendar.current.startOfDay(for: date)
            if startOfTarget > startOfToday {
                return .upcoming
            } else {
                return .noneTaken
            }
        }
    }

    private func statusColor(for status: DayAdherenceStatus, isSelected: Bool) -> Color {
        if isSelected {
            switch status {
            case .complete: return Color(red: 0.04, green: 0.08, blue: 0.12)
            case .partial: return Color(red: 0.85, green: 0.45, blue: 0.1)
            case .noneTaken: return Color(red: 0.75, green: 0.15, blue: 0.15)
            case .upcoming, .noneScheduled: return Color(red: 0.04, green: 0.08, blue: 0.12).opacity(0.4)
            }
        } else {
            switch status {
            case .complete: return Color.mint
            case .partial: return Color.orange
            case .noneTaken: return Color.red.opacity(0.85)
            case .upcoming: return Color.white.opacity(0.3)
            case .noneScheduled: return Color.clear
            }
        }
    }

    private func addMedication(_ medication: Medication) {
        medications.append(medication)
        scheduleNotifications()
    }

    private func updateMedication(_ medication: Medication) {
        if let index = medications.firstIndex(where: { $0.id == medication.id }) {
            medications[index] = medication
            scheduleNotifications()
        }
    }

    private func deleteMedication(_ medication: Medication) {
        medications.removeAll { $0.id == medication.id }
        doseLogs.removeAll { $0.medicationID == medication.id }
        scheduleNotifications()
    }

    private func scheduleNotifications() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                if granted {
                    self.notificationStatus = "Reminders updated"
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                        self.notificationStatus = ""
                    }
                }
            }
        }
    }
}

// MARK: - Medications Management View

private struct MedicationsManagementView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var medications: [Medication]
    let onAddMedication: (Medication) -> Void
    let onUpdateMedication: (Medication) -> Void
    let onDeleteMedication: (Medication) -> Void

    @State private var searchText = ""
    @State private var selectedMedicationToEdit: Medication?
    @State private var isShowingAddMedication = false

    private var filteredMedications: [Medication] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return medications }
        return medications.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var totalDailyDoses: Int {
        medications.reduce(0) { $0 + $1.times.count }
    }

    private var totalMonthlyCost: Double {
        medications.reduce(0.0) { $0 + $1.monthlyCost }
    }

    private var acaCoveredCount: Int {
        medications.filter { $0.isACAPreventive }.count
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 12) {
                    if !medications.isEmpty {
                        statsBanner
                    }

                    MedicationsListView(
                        medications: filteredMedications,
                        totalMedicationCount: medications.count,
                        searchText: searchText,
                        onSelectMedication: { medication in
                            selectedMedicationToEdit = medication
                        },
                        onDeleteMedication: onDeleteMedication,
                        onAddMedication: {
                            isShowingAddMedication = true
                        }
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 10)
            }
            .searchable(text: $searchText, prompt: "Search medications")
            .navigationTitle("Medications")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) {
                        dismiss()
                    }
                    .accessibilityLabel("Close")
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isShowingAddMedication = true
                    } label: {
                        Label("Add", systemImage: "plus")
                            .labelStyle(.titleAndIcon)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.mint)
                    .accessibilityLabel("Add medication")
                }
            }
            .sheet(item: $selectedMedicationToEdit) { medication in
                MedicationEditorView(
                    medication: medication,
                    onSave: { updated in
                        onUpdateMedication(updated)
                    },
                    onDelete: { deleted in
                        onDeleteMedication(deleted)
                    }
                )
                .preferredColorScheme(.dark)
            }
            .sheet(isPresented: $isShowingAddMedication) {
                AddMedicationSheet { newMed in
                    onAddMedication(newMed)
                }
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
            }
        }
        .tint(.mint)
        .preferredColorScheme(.dark)
    }

    private var statsBanner: some View {
        VStack(spacing: 9) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(medications.count) Active \(medications.count == 1 ? "Medication" : "Medications")")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("\(totalDailyDoses) scheduled daily \(totalDailyDoses == 1 ? "dose" : "doses")")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.88))
                }

                Spacer()

                Image(systemName: "cross.vial.fill")
                    .font(.title3)
                    .foregroundStyle(.mint)
                    .frame(width: 40, height: 40)
                    .background(.mint.opacity(0.2), in: Circle())
            }

            Divider()
                .background(.white.opacity(0.12))

            HStack {
                Label {
                    Text("Monthly Medication Cost:")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                } icon: {
                    Image(systemName: "dollarsign.circle.fill")
                        .foregroundStyle(.mint)
                }

                Spacer()

                Text(totalMonthlyCost.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD")) + "/mo")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(totalMonthlyCost == 0 ? Color.mint : .white)

                if acaCoveredCount > 0 {
                    Text("(\(acaCoveredCount) $0 ACA)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.mint)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.25, blue: 0.28), Color(red: 0.08, green: 0.15, blue: 0.21)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        )
    }
}

// MARK: - Manual Medication Entry

private struct ManualDoseEntrySheet: View {
    @Environment(\.dismiss) private var dismiss

    let scheduledFor: Date
    let medications: [Medication]
    let onSave: (ManualDoseEntry) -> Void

    @State private var currentStep = 1
    @State private var medicationSearchText = ""
    @State private var selectedMedication: Medication?
    @State private var selectedTime: DoseTime = .morning
    @FocusState private var isNameFieldFocused: Bool

    private var matchingMedications: [Medication] {
        let query = medicationSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return medications }
        return medications.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var canAdvance: Bool {
        selectedMedication != nil
    }

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.08, blue: 0.12)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Add medication entry")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text(scheduledFor.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.65))
                    }

                    Spacer()

                    Text("Step \(currentStep) of 2")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.mint)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.mint.opacity(0.14), in: Capsule())
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 18)

                Divider()
                    .overlay(Color.white.opacity(0.1))

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if currentStep == 1 {
                            Text("What did you take?")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(.white)

                            Text("Choose an existing medication for this one-time entry.")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.75))

                            TextField("Search medications", text: $medicationSearchText)
                                .textFieldStyle(.plain)
                                .font(.body)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .frame(height: 52)
                                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(isNameFieldFocused ? Color.mint : Color.white.opacity(0.12), lineWidth: isNameFieldFocused ? 1.5 : 1)
                                )
                                .focused($isNameFieldFocused)
                                .onChange(of: medicationSearchText) { _, newValue in
                                    if selectedMedication?.name != newValue {
                                        selectedMedication = nil
                                    }
                                }

                            if matchingMedications.isEmpty {
                                Text("No matching medications in your list.")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            } else {
                                VStack(spacing: 8) {
                                    ForEach(matchingMedications) { medication in
                                        let isSelected = selectedMedication?.id == medication.id
                                        Button {
                                            selectedMedication = medication
                                            medicationSearchText = medication.name
                                            isNameFieldFocused = false
                                        } label: {
                                            HStack {
                                                Text(medication.name)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(.white)
                                                Spacer()
                                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                    .foregroundStyle(isSelected ? .mint : .white.opacity(0.28))
                                            }
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 12)
                                            .background(isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(isSelected ? Color.mint : Color.white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
                                            )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        } else {
                            Text("When did you take it?")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(.white)

                            Text("Choose the closest time of day for your record.")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.75))

                            VStack(spacing: 10) {
                                ForEach(DoseTime.allCases) { time in
                                    let isSelected = selectedTime == time
                                    Button {
                                        selectedTime = time
                                    } label: {
                                        HStack(spacing: 12) {
                                            Image(systemName: time.symbol)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(isSelected ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white.opacity(0.75))
                                                .frame(width: 38, height: 38)
                                                .background(isSelected ? Color.mint : Color.white.opacity(0.09), in: Circle())

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(time.title)
                                                    .font(.subheadline.weight(.bold))
                                                    .foregroundStyle(.white)
                                                Text(time.displayTime)
                                                    .font(.caption)
                                                    .foregroundStyle(isSelected ? .mint.opacity(0.9) : .white.opacity(0.6))
                                            }

                                            Spacer()

                                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                .font(.title3)
                                                .foregroundStyle(isSelected ? .mint : .white.opacity(0.28))
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 12)
                                        .background(isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .stroke(isSelected ? Color.mint : Color.white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
                                        )
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("\(time.title), \(time.displayTime)")
                                    .accessibilityValue(isSelected ? "Selected" : "Not selected")
                                }
                            }
                        }
                    }
                    .padding(20)
                }

                VStack(spacing: 10) {
                    if currentStep == 2 {
                        Text("\(selectedMedication?.name ?? "Medication") • One-time entry")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.6))
                            .lineLimit(1)
                    }

                    Button {
                        if currentStep == 1 {
                            isNameFieldFocused = false
                            withAnimation(.easeInOut(duration: 0.22)) {
                                currentStep = 2
                            }
                        } else {
                            guard let selectedMedication else { return }
                            onSave(
                                ManualDoseEntry(
                                    id: UUID(),
                                    name: selectedMedication.name,
                                    doseTime: selectedTime,
                                    scheduledFor: Calendar.current.startOfDay(for: scheduledFor),
                                    isTaken: false
                                )
                            )
                            dismiss()
                        }
                    } label: {
                        Text(currentStep == 1 ? "Next" : "Add to daily doses")
                            .font(.body.weight(.bold))
                            .foregroundStyle((currentStep == 1 && !canAdvance) ? .white.opacity(0.45) : Color(red: 0.04, green: 0.08, blue: 0.12))
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background((currentStep == 1 && !canAdvance) ? Color.white.opacity(0.12) : Color.mint, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(currentStep == 1 && !canAdvance)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
        }
        .tint(.mint)
        .preferredColorScheme(.dark)
        .onAppear {
            isNameFieldFocused = true
        }
    }
}

// MARK: - Add Medication Sheet

private struct AddMedicationSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onSave: (Medication) -> Void

    private enum ActivePicker: Equatable {
        case medicationQuickPick
        case monthlyCost
        case refillReminder
        case dailyFrequency
        case doseTimes
        case daysOfWeek
    }

    @State private var currentStep = 1
    @State private var medicationName: String
    @State private var monthlyCost: Double
    @State private var selectedFrequency = 1
    @State private var selectedDays = Set(Weekday.allCases)
    @State private var selectedTimes: Set<DoseTime> = [.morning]
    @State private var nextRefillDate: Date?
    @State private var activePicker: ActivePicker?

    @FocusState private var isNameFieldFocused: Bool
    @State private var isSuggestionsDismissed = false
    @State private var rxNormSuggestions: [PrescriptionDrug] = []

    @State private var isShowingCustomCostSheet = false
    @State private var customCostText = ""
    @State private var isShowingCustomRefillSheet = false
    @State private var draftRefillDate = Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now

    init(
        initialName: String = "",
        initialCost: Double = 0.0,
        onSave: @escaping (Medication) -> Void
    ) {
        self.onSave = onSave
        _medicationName = State(initialValue: initialName)
        _monthlyCost = State(initialValue: initialCost)
        _nextRefillDate = State(initialValue: nil)
    }

    private var trimmedName: String {
        medicationName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canAdvanceFromStep1: Bool {
        !trimmedName.isEmpty
    }

    private var canSave: Bool {
        !trimmedName.isEmpty
    }

    private var matchedDrug: PrescriptionDrug? {
        PrescriptionDrugDatabase.findMatch(for: medicationName)
    }

    private var isACAPreventive: Bool {
        matchedDrug?.isACAPreventive == true || ACAPreventiveDatabase.isACAPreventive(name: medicationName)
    }

    private var suggestions: [PrescriptionDrug] {
        guard isNameFieldFocused, !isSuggestionsDismissed, !trimmedName.isEmpty else { return [] }
        let localSuggestions = PrescriptionDrugDatabase.suggestions(for: trimmedName, limit: 3)
        var uniqueSuggestions = localSuggestions
        for drug in rxNormSuggestions where !uniqueSuggestions.contains(where: { $0.rxcui == drug.rxcui || $0.name.localizedCaseInsensitiveCompare(drug.name) == .orderedSame }) {
            uniqueSuggestions.append(drug)
        }
        return Array(uniqueSuggestions.prefix(3))
    }

    private var formattedMonthlyCost: String {
        monthlyCost.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }

    private var refillDisplayText: String {
        guard let date = nextRefillDate else { return "Off" }
        return date.formatted(.dateTime.month(.abbreviated).day().year())
    }

    private var orderedSelectedTimes: [DoseTime] {
        DoseTime.allCases.filter { selectedTimes.contains($0) }
    }

    private var daysDisplayText: String {
        let weekdays: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
        let weekends: Set<Weekday> = [.saturday, .sunday]
        if selectedDays.isEmpty {
            return "Not scheduled"
        } else if selectedDays.count == Weekday.allCases.count {
            return "Every day"
        } else if selectedDays == weekdays {
            return "Weekdays (Mon–Fri)"
        } else if selectedDays == weekends {
            return "Weekends (Sat–Sun)"
        } else {
            return selectedDays
                .sorted { $0.calendarValue < $1.calendarValue }
                .map { String($0.accessibilityName.prefix(3)) }
                .joined(separator: ", ")
        }
    }

    private var isDoseTimeOverlayPresented: Binding<Bool> {
        Binding(
            get: { activePicker == .doseTimes },
            set: { isPresented in
                if !isPresented, activePicker == .doseTimes {
                    activePicker = nil
                }
            }
        )
    }

    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.08, blue: 0.12)
                .ignoresSafeArea()
                .onTapGesture {
                    isNameFieldFocused = false
                }

            VStack(alignment: .leading, spacing: 0) {
                topHeader

                Divider()
                    .overlay(Color.white.opacity(0.1))

                if currentStep == 1 {
                    stepOneForm
                        .transition(.asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .leading)))
                } else {
                    stepTwoForm
                        .transition(.asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .trailing)))
                }

                Spacer(minLength: 16)

                bottomActionArea
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)

            activePickerOverlay
        }
        .animation(.spring(response: 0.24, dampingFraction: 0.86), value: activePicker)
        .tint(.mint)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isShowingCustomCostSheet) {
            customCostSheet
                .presentationDetents([.height(230)])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $isShowingCustomRefillSheet) {
            customRefillSheet
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
                .preferredColorScheme(.dark)
        }
    }

    // MARK: - In-Sheet Popover Overlays

    @ViewBuilder
    private var activePickerOverlay: some View {
        switch activePicker {
        case .medicationQuickPick:
            MedicationQuickPickOverlay(
                selectedName: medicationName,
                onSelectDrug: { drug in
                    applySuggestedDrug(drug)
                },
                onSelectACA: { aca in
                    isNameFieldFocused = false
                    isSuggestionsDismissed = true
                    medicationName = aca.name
                    monthlyCost = 0.0
                },
                onDismiss: dismissActivePicker
            )

        case .monthlyCost:
            MonthlyCostPickerOverlay(
                monthlyCost: $monthlyCost,
                isACAPreventive: isACAPreventive,
                onChooseCustom: {
                    customCostText = monthlyCost > 0 ? String(format: "%.2f", monthlyCost) : ""
                    isShowingCustomCostSheet = true
                },
                onDismiss: dismissActivePicker
            )

        case .refillReminder:
            RefillReminderPickerOverlay(
                nextRefillDate: $nextRefillDate,
                onChooseCustomDate: {
                    draftRefillDate = nextRefillDate ?? (Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now)
                    isShowingCustomRefillSheet = true
                },
                onDismiss: dismissActivePicker
            )

        case .dailyFrequency:
            DailyFrequencyPickerOverlay(
                selectedFrequency: $selectedFrequency,
                selectedTimes: $selectedTimes,
                onDismiss: dismissActivePicker
            )

        case .doseTimes:
            DoseTimePickerOverlay(
                isPresented: isDoseTimeOverlayPresented,
                selection: $selectedTimes,
                title: "Time of day to take dose",
                subtitle: "Select all that apply"
            ) { updated in
                selectedFrequency = min(updated.count, 3)
            }

        case .daysOfWeek:
            WeekdayPickerOverlay(
                selectedDays: $selectedDays,
                onDismiss: dismissActivePicker
            )

        case nil:
            EmptyView()
        }
    }

    private func openPicker(_ picker: ActivePicker) {
        isNameFieldFocused = false
        isSuggestionsDismissed = true
        withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
            activePicker = picker
        }
    }

    private func dismissActivePicker() {
        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
            activePicker = nil
        }
    }

    // MARK: - Header

    private var topHeader: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Button {
                    if activePicker != nil {
                        dismissActivePicker()
                    } else if currentStep == 1 {
                        dismiss()
                    } else {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            currentStep = 1
                        }
                    }
                } label: {
                    Image(systemName: currentStep == 1 ? "xmark" : "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(.white.opacity(0.09), in: Circle())
                        .overlay(
                            Circle()
                                .stroke(.white.opacity(0.14), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(currentStep == 1 ? "Close" : "Back to medication details")

                Spacer()

                HStack(spacing: 8) {
                    HStack(spacing: 5) {
                        Capsule()
                            .fill(Color.mint)
                            .frame(width: 22, height: 4)
                        Capsule()
                            .fill(currentStep >= 2 ? Color.mint : Color.white.opacity(0.2))
                            .frame(width: 22, height: 4)
                    }

                    Text("Step \(currentStep) of 2")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }

            Text(currentStep == 1 ? "Medication details" : "Dosing schedule")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 18)
    }

    // MARK: - Step 1: Medication Details

    private var stepOneForm: some View {
        VStack(spacing: 0) {
            medicationNameRow
                .zIndex(20)

            rowDivider

            monthlyCostRow

            rowDivider

            refillReminderRow

            rowDivider
        }
    }

    private var medicationNameRow: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Medication")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.55))

                        if isACAPreventive {
                            Text("ACA $0 Copay")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.mint)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(.mint.opacity(0.18), in: Capsule())
                        }
                    }

                    TextField("Search or enter name", text: $medicationName)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($isNameFieldFocused)
                        .onSubmit {
                            isNameFieldFocused = false
                        }
                        .onChange(of: isNameFieldFocused) { _, focused in
                            if focused {
                                isSuggestionsDismissed = false
                            }
                        }
                        .task(id: "\(isNameFieldFocused)-\(medicationName)") {
                            await refreshRxNormSuggestions()
                        }
                }

                Spacer(minLength: 8)

                if !medicationName.isEmpty && isNameFieldFocused {
                    Button {
                        medicationName = ""
                        monthlyCost = 0.0
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear medication name")
                }

                Button {
                    openPicker(.medicationQuickPick)
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(activePicker == .medicationQuickPick ? .mint : .white.opacity(0.65))
                        .rotationEffect(.degrees(activePicker == .medicationQuickPick ? 180 : 0))
                        .frame(width: 32, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choose medication from list")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 15)
        }
        .overlay(alignment: .top) {
            if !suggestions.isEmpty {
                suggestionsOverlay
                    .offset(y: 74)
            }
        }
    }

    private var suggestionsOverlay: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label("SUGGESTIONS", systemImage: "sparkles")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(.mint)
                Spacer()
                Button("Dismiss") {
                    withAnimation(.easeOut(duration: 0.15)) {
                        isSuggestionsDismissed = true
                        isNameFieldFocused = false
                    }
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.65))
            }
            .padding(.horizontal, 4)

            ForEach(suggestions) { drug in
                Button {
                    applySuggestedDrug(drug)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: drug.isACAPreventive ? "shield.checkmark.fill" : "pills.fill")
                            .font(.caption)
                            .foregroundStyle(drug.isACAPreventive ? .mint : .blue)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(drug.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(drug.category) • \(drug.subcategory)")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.65))
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        Text(
                            drug.estimatePrice(plan: InsurancePlanStore.getActivePlan()).copay,
                            format: .currency(code: Locale.current.currency?.identifier ?? "USD")
                        )
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background((drug.isACAPreventive ? Color.mint : Color.blue).opacity(0.2), in: Capsule())
                        .foregroundStyle(drug.isACAPreventive ? .mint : .blue)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(
            Color(red: 0.08, green: 0.13, blue: 0.19),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.45), radius: 16, x: 0, y: 8)
        .padding(.horizontal, 16)
    }

    private var monthlyCostRow: some View {
        Button {
            openPicker(.monthlyCost)
        } label: {
            dropdownRowContent(
                label: "Monthly cost",
                badge: isACAPreventive ? "ACA $0 Mandate" : nil,
                value: "\(formattedMonthlyCost) / mo",
                valueColor: monthlyCost == 0 ? .mint : .white,
                isExpanded: activePicker == .monthlyCost
            )
        }
        .buttonStyle(.plain)
    }

    private var refillReminderRow: some View {
        Button {
            openPicker(.refillReminder)
        } label: {
            dropdownRowContent(
                label: "Refill reminder",
                value: refillDisplayText,
                valueColor: nextRefillDate == nil ? .white.opacity(0.65) : .white,
                isExpanded: activePicker == .refillReminder
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Step 2: Dosing Schedule

    private var stepTwoForm: some View {
        VStack(spacing: 0) {
            frequencyRow

            rowDivider

            doseTimesRow

            rowDivider

            daysOfWeekRow

            rowDivider
        }
    }

    private var frequencyRow: some View {
        Button {
            openPicker(.dailyFrequency)
        } label: {
            dropdownRowContent(
                label: "Daily frequency",
                value: "\(selectedFrequency)x daily",
                isExpanded: activePicker == .dailyFrequency
            )
        }
        .buttonStyle(.plain)
    }

    private var doseTimesRow: some View {
        Button {
            openPicker(.doseTimes)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Time of day to take dose")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))

                    if orderedSelectedTimes.isEmpty {
                        Text("Select dose times")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.orange)
                    } else {
                        HStack(spacing: 6) {
                            ForEach(orderedSelectedTimes) { time in
                                HStack(spacing: 5) {
                                    Image(systemName: time.symbol)
                                        .font(.system(size: 11, weight: .bold))
                                    Text(time.title)
                                        .font(.caption.weight(.bold))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.mint.opacity(0.18), in: Capsule())
                                .foregroundStyle(.mint)
                                .overlay(
                                    Capsule()
                                        .stroke(Color.mint.opacity(0.35), lineWidth: 1)
                                )
                            }
                        }
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(activePicker == .doseTimes ? .mint : .white.opacity(0.65))
                    .rotationEffect(.degrees(activePicker == .doseTimes ? 180 : 0))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(activePicker == .doseTimes ? Color.mint.opacity(0.06) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Time of day to take dose")
        .accessibilityValue(
            orderedSelectedTimes.isEmpty
                ? "None selected"
                : orderedSelectedTimes.map(\.title).joined(separator: ", ")
        )
    }

    private var daysOfWeekRow: some View {
        Button {
            openPicker(.daysOfWeek)
        } label: {
            dropdownRowContent(
                label: "Days of week",
                value: daysDisplayText,
                valueColor: selectedDays.isEmpty ? .orange : .white,
                isExpanded: activePicker == .daysOfWeek
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom CTA

    private var bottomActionArea: some View {
        VStack(spacing: 10) {
            if currentStep == 2 {
                Text("\(trimmedName) • \(formattedMonthlyCost)/mo")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }

            Button {
                if currentStep == 1 {
                    isNameFieldFocused = false
                    withAnimation(.easeInOut(duration: 0.22)) {
                        currentStep = 2
                    }
                } else {
                    saveMedication()
                }
            } label: {
                Text(currentStep == 1 ? "Next" : "Save medication")
                    .font(.body.weight(.bold))
                    .foregroundStyle(isPrimaryActionEnabled ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white.opacity(0.45))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(
                        isPrimaryActionEnabled ? Color.mint : Color.white.opacity(0.12),
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
            .disabled(!isPrimaryActionEnabled)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 16)
    }

    private var isPrimaryActionEnabled: Bool {
        currentStep == 1 ? canAdvanceFromStep1 : canSave
    }

    // MARK: - Reusable Row Chrome

    private func dropdownRowContent(
        label: String,
        badge: String? = nil,
        value: String,
        valueColor: Color = .white,
        isExpanded: Bool = false
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(label)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))

                    if let badge {
                        Text(badge)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.mint)
                    }
                }

                Text(value)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.down")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isExpanded ? .mint : .white.opacity(0.65))
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(isExpanded ? Color.mint.opacity(0.06) : Color.clear)
        .contentShape(Rectangle())
    }

    private var rowDivider: some View {
        Divider()
            .overlay(Color.white.opacity(0.1))
            .padding(.leading, 20)
    }

    // MARK: - Compact Input Sheets

    private var customCostSheet: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 8) {
                        Text("$")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.white.opacity(0.75))

                        TextField("0.00", text: $customCostText)
                            .font(.title2.weight(.semibold))
                            .keyboardType(.decimalPad)
                            .foregroundStyle(.white)
                    }
                    .padding(14)
                    .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button("Apply") {
                        let sanitized = customCostText.filter { "0123456789.".contains($0) }
                        monthlyCost = max(0, Double(sanitized) ?? 0.0)
                        isShowingCustomCostSheet = false
                    }
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(Color.mint, in: Capsule())
                    .buttonStyle(.plain)
                }
                .padding(20)
            }
            .navigationTitle("Monthly Cost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isShowingCustomCostSheet = false
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Set $0") {
                        monthlyCost = 0.0
                        isShowingCustomCostSheet = false
                    }
                    .foregroundStyle(.mint)
                }
            }
        }
    }

    private var customRefillSheet: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()

                DatePicker(
                    "Next refill date",
                    selection: $draftRefillDate,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .tint(.mint)
                .padding(.horizontal, 16)
            }
            .navigationTitle("Refill Date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        isShowingCustomRefillSheet = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        nextRefillDate = draftRefillDate
                        isShowingCustomRefillSheet = false
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(.mint)
                }
            }
        }
    }

    // MARK: - Helpers

    private func applySuggestedDrug(_ drug: PrescriptionDrug) {
        withAnimation(.easeOut(duration: 0.15)) {
            isSuggestionsDismissed = true
            isNameFieldFocused = false
            medicationName = drug.name
            monthlyCost = drug.estimatePrice(plan: InsurancePlanStore.getActivePlan()).copay
        }
    }

    private func refreshRxNormSuggestions() async {
        guard isNameFieldFocused, trimmedName.count >= 2 else {
            rxNormSuggestions = []
            return
        }

        try? await Task.sleep(nanoseconds: 250_000_000)
        guard !Task.isCancelled else { return }
        rxNormSuggestions = await RxNormDrugService.shared.search(query: trimmedName, limit: 3)
    }

    private func saveMedication() {
        let medication = Medication(
            id: UUID(),
            name: trimmedName,
            days: selectedDays,
            times: selectedTimes,
            monthlyCost: monthlyCost,
            nextRefillDate: nextRefillDate
        )
        onSave(medication)
        dismiss()
    }
}

// MARK: - Medication Editor View

private struct MedicationEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let medication: Medication
    let onSave: (Medication) -> Void
    let onDelete: (Medication) -> Void

    @State private var name: String
    @State private var monthlyCost: Double
    @State private var selectedTimes: Set<DoseTime>
    @State private var selectedDays: Set<Weekday>
    @State private var nextRefillDate: Date?
    @State private var isShowingDeleteConfirmation = false

    init(
        medication: Medication,
        onSave: @escaping (Medication) -> Void,
        onDelete: @escaping (Medication) -> Void
    ) {
        self.medication = medication
        self.onSave = onSave
        self.onDelete = onDelete
        _name = State(initialValue: medication.name)
        _monthlyCost = State(initialValue: medication.monthlyCost)
        _selectedTimes = State(initialValue: medication.times)
        _selectedDays = State(initialValue: medication.days)
        _nextRefillDate = State(initialValue: medication.nextRefillDate)
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        MedicationEditorHeader(name: medication.name)

                        // In-line predictive name editor
                        MedicationNameEditor(name: $name) { suggested in
                            name = suggested.name
                            monthlyCost = suggested.estimatePrice(plan: InsurancePlanStore.getActivePlan()).copay
                        }

                        // Monthly Cost Section (shows $0 default or ACA benefit)
                        MedicationCostEditor(monthlyCost: $monthlyCost, medicationName: name)

                        RefillDatePickerSection(nextRefillDate: $nextRefillDate)

                        MedicationDaysEditor(selectedDays: $selectedDays)

                        if !selectedDays.isEmpty {
                            MedicationScheduleEditor(selectedTimes: $selectedTimes)
                        }

                        Button(role: .destructive) {
                            isShowingDeleteConfirmation = true
                        } label: {
                            Label("Delete medication", systemImage: "trash")
                                .font(.headline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                        .padding(.top, 4)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Edit Medication")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .font(.body.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(
                            Medication(
                                id: medication.id,
                                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                                days: selectedDays,
                                times: selectedTimes,
                                monthlyCost: monthlyCost,
                                nextRefillDate: nextRefillDate
                            )
                        )
                        dismiss()
                    }
                    .font(.body.weight(.bold))
                    .foregroundStyle(.mint)
                    .disabled(!canSave)
                }
            }
            .tint(.mint)
            .alert("Delete \(medication.name)?", isPresented: $isShowingDeleteConfirmation) {
                Button("Delete", role: .destructive) {
                    onDelete(medication)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the medication, its reminders, and its dose history.")
            }
        }
    }
}

private struct MedicationEditorHeader: View {
    let name: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "pills.fill")
                .font(.title2)
                .foregroundStyle(.mint)
                .frame(width: 56, height: 56)
                .background(.mint.opacity(0.18), in: Circle())
                .overlay(Circle().stroke(.mint.opacity(0.3), lineWidth: 1))

            VStack(alignment: .leading, spacing: 4) {
                Text("Medication details")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                Text("Keep your treatment plan up to date.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.85))
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Editing \(name)")
    }
}

// MARK: - In-line Predictive Medication Name Editor

private struct MedicationNameEditor: View {
    @Binding var name: String
    var onSelectSuggestedMedication: ((PrescriptionDrug) -> Void)?

    @FocusState private var isNameFieldFocused: Bool
    @State private var isSuggestionsDismissed = false
    @State private var rxNormSuggestions: [PrescriptionDrug] = []

    private var suggestions: [PrescriptionDrug] {
        let query = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isNameFieldFocused, !isSuggestionsDismissed, !query.isEmpty else { return [] }
        let localSuggestions = PrescriptionDrugDatabase.suggestions(for: query, limit: 3)
        var uniqueSuggestions = localSuggestions
        for drug in rxNormSuggestions where !uniqueSuggestions.contains(where: { $0.rxcui == drug.rxcui || $0.name.localizedCaseInsensitiveCompare(drug.name) == .orderedSame }) {
            uniqueSuggestions.append(drug)
        }
        return Array(uniqueSuggestions.prefix(3))
    }

    private var matchedDrug: PrescriptionDrug? {
        PrescriptionDrugDatabase.findMatch(for: name)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Medication name", systemImage: "text.cursor")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

            TextField("e.g. Adderall, Vyvanse, Aspirin", text: $name)
                .textInputAutocapitalization(.words)
                .focused($isNameFieldFocused)
                .padding(14)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .foregroundStyle(.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(matchedDrug != nil ? Color.mint : .white.opacity(0.15), lineWidth: 1)
                )
                .onChange(of: isNameFieldFocused) { _, isFocused in
                    if isFocused {
                        isSuggestionsDismissed = false
                    }
                }
                .task(id: "\(isNameFieldFocused)-\(name)") {
                    await refreshRxNormSuggestions()
                }

            if let matched = matchedDrug, matched.isACAPreventive {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.mint)
                        .font(.caption)
                    Text("Guaranteed $0 Copay (ACA Preventive Care • \(matched.category))")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.mint)
                }
                .padding(.horizontal, 4)
                .padding(.top, 2)
            }

            // In-line predictive suggestions
            if !suggestions.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("MEDICATION SUGGESTIONS", systemImage: "sparkles")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundStyle(.mint)
                        Spacer()
                        Button("Dismiss") {
                            withAnimation { isSuggestionsDismissed = true }
                        }
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                    }
                    .padding(.horizontal, 2)
                    .padding(.top, 4)

                    VStack(spacing: 6) {
                        ForEach(suggestions) { med in
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                    isSuggestionsDismissed = true
                                    isNameFieldFocused = false
                                    name = med.name
                                    onSelectSuggestedMedication?(med)
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: med.isACAPreventive ? "shield.checkmark.fill" : "pills.fill")
                                        .font(.caption)
                                        .foregroundStyle(med.isACAPreventive ? .mint : .blue)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(med.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .multilineTextAlignment(.leading)
                                        Text("\(med.category) • \(med.subcategory)")
                                            .font(.caption2)
                                            .foregroundStyle(.white.opacity(0.65))
                                    }

                                    Spacer(minLength: 4)

                                    Text(med.estimatePrice(plan: InsurancePlanStore.getActivePlan()).copay, format: .currency(code: Locale.current.currency?.identifier ?? "USD"))
                                        .font(.caption2.weight(.bold))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background((med.isACAPreventive ? Color.mint : Color.blue).opacity(0.2), in: Capsule())
                                        .foregroundStyle(med.isACAPreventive ? .mint : .blue)
                                }
                                .padding(10)
                                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(.white.opacity(0.08), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(18)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func refreshRxNormSuggestions() async {
        let query = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isNameFieldFocused, query.count >= 2 else {
            rxNormSuggestions = []
            return
        }

        try? await Task.sleep(nanoseconds: 250_000_000)
        guard !Task.isCancelled else { return }
        rxNormSuggestions = await RxNormDrugService.shared.search(query: query, limit: 3)
    }
}

// MARK: - Monthly Cost Editor Section

private struct MedicationCostEditor: View {
    @Binding var monthlyCost: Double
    let medicationName: String

    @State private var isEditingCustomCost = false
    @State private var customCostString = ""

    private var isACAPreventive: Bool {
        ACAPreventiveDatabase.isACAPreventive(name: medicationName)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Monthly cost", systemImage: "dollarsign.circle.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Text(monthlyCost.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD")))
                    .font(.title3.weight(.bold))
                    .foregroundStyle(monthlyCost == 0 ? Color.mint : .white)
            }

            if isACAPreventive {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "shield.checkmark.fill")
                        .font(.title3)
                        .foregroundStyle(.mint)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 3) {
                        Text("ACA $0 Copay Mandate")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.mint)
                        Text("Under the Affordable Care Act, non-grandfathered health plans must provide this preventive medication with $0 out-of-pocket copay.")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                            .lineSpacing(2)
                    }
                }
                .padding(14)
                .background(.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(.mint.opacity(0.3), lineWidth: 1)
                )
            } else {
                Text("Selecting a suggested medication applies an estimate from your active plan's drug tier. You can still enter your actual out-of-pocket cost below.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
            }

            // Quick Presets
            HStack(spacing: 8) {
                costPresetButton(title: "$0 (Free)", amount: 0.0)
                costPresetButton(title: "$5", amount: 5.0)
                costPresetButton(title: "$10", amount: 10.0)
                costPresetButton(title: "$20", amount: 20.0)
                costPresetButton(title: "Custom", isCustom: true)
            }

            if isEditingCustomCost {
                HStack {
                    Text("$")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white.opacity(0.8))
                    TextField("0.00", text: $customCostString)
                        .keyboardType(.decimalPad)
                        .foregroundStyle(.white)
                        .onChange(of: customCostString) { _, newVal in
                            if let val = Double(newVal.filter { "0123456789.".contains($0) }) {
                                monthlyCost = max(0, val)
                            }
                        }
                    if monthlyCost > 0 {
                        Button("Reset to $0") {
                            monthlyCost = 0.0
                            customCostString = ""
                            isEditingCustomCost = false
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.mint)
                    }
                }
                .padding(12)
                .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        }
        .padding(18)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onAppear {
            if monthlyCost > 0 {
                customCostString = String(format: "%.2f", monthlyCost)
                if ![0.0, 5.0, 10.0, 20.0].contains(monthlyCost) {
                    isEditingCustomCost = true
                }
            }
        }
    }

    private func costPresetButton(title: String, amount: Double = 0.0, isCustom: Bool = false) -> some View {
        let isSelected = isCustom ? isEditingCustomCost : (monthlyCost == amount && !isEditingCustomCost)
        return Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                if isCustom {
                    isEditingCustomCost = true
                } else {
                    isEditingCustomCost = false
                    monthlyCost = amount
                }
            }
        } label: {
            Text(title)
                .font(.caption.weight(isSelected ? .bold : .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    isSelected ? Color.mint : Color.white.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
                .foregroundStyle(isSelected ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white)
        }
        .buttonStyle(.plain)
    }
}

private struct MedicationScheduleEditor: View {
    @Binding var selectedTimes: Set<DoseTime>

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Daily reminders", systemImage: "clock.fill")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

            Text("Choose when you take this medication, or mark it as not scheduled.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))

            HStack(spacing: 10) {
                ForEach(DoseTime.allCases) { time in
                    Button {
                        toggle(time)
                    } label: {
                        VStack(spacing: 7) {
                            Image(systemName: time.symbol)
                                .font(.headline)
                            Text(time.title)
                                .font(.caption.weight(.bold))
                            Text(time.displayTime)
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(selectedTimes.contains(time) ? Color.mint : Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .foregroundStyle(selectedTimes.contains(time) ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(selectedTimes.contains(time) ? Color.mint : Color.white.opacity(0.15), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(time.title) dose at \(time.displayTime)")
                    .accessibilityValue(selectedTimes.contains(time) ? "Selected" : "Not selected")
                }
            }

        }
        .padding(18)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func toggle(_ time: DoseTime) {
        if selectedTimes.contains(time) {
            selectedTimes.remove(time)
        } else {
            selectedTimes.insert(time)
        }
    }
}

private struct MedicationDaysEditor: View {
    @Binding var selectedDays: Set<Weekday>

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Days of the week", systemImage: "calendar")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

            Text("Choose the days to take this medication, or mark it as not scheduled.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))

            HStack(spacing: 6) {
                ForEach(Weekday.allCases) { day in
                    Button(day.shortName) {
                        toggle(day)
                    }
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(selectedDays.contains(day) ? Color.mint : Color.white.opacity(0.12), in: Circle())
                    .foregroundStyle(selectedDays.contains(day) ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white)
                    .overlay(
                        Circle()
                            .stroke(selectedDays.contains(day) ? Color.mint : Color.white.opacity(0.15), lineWidth: 1)
                    )
                    .accessibilityLabel(day.accessibilityName)
                    .accessibilityValue(selectedDays.contains(day) ? "Selected" : "Not selected")
                }
            }

        }
        .padding(18)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func toggle(_ day: Weekday) {
        if selectedDays.contains(day) {
            selectedDays.remove(day)
        } else {
            selectedDays.insert(day)
        }
    }
}


// MARK: - Refill Date Editor

private struct RefillDatePickerSection: View {
    @Binding var nextRefillDate: Date?
    @State private var isTrackingRefill: Bool

    init(nextRefillDate: Binding<Date?>) {
        _nextRefillDate = nextRefillDate
        _isTrackingRefill = State(initialValue: nextRefillDate.wrappedValue != nil)
    }

    private var fallbackDate: Date {
        Calendar.current.date(byAdding: .day, value: 30, to: .now) ?? .now
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Refill tracking", systemImage: "calendar.badge.clock")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

            Text("We’ll keep the next pickup date visible so you can stay on schedule.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.78))

            Toggle("Track next refill", isOn: $isTrackingRefill)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .tint(.mint)
                .onChange(of: isTrackingRefill) { _, enabled in
                    if enabled {
                        nextRefillDate = nextRefillDate ?? fallbackDate
                    } else {
                        nextRefillDate = nil
                    }
                }

            if isTrackingRefill {
                DatePicker(
                    "Next refill date",
                    selection: Binding(
                        get: { nextRefillDate ?? fallbackDate },
                        set: { nextRefillDate = $0 }
                    ),
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .tint(.mint)
                .foregroundStyle(.white)
                .accessibilityHint("Choose the date you expect to pick up this medication")
            }
        }
        .padding(18)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

// MARK: - Models and Persistence

struct Medication: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var name: String
    var days: Set<Weekday>
    var times: Set<DoseTime>
    var monthlyCost: Double
    var nextRefillDate: Date?

    init(
        id: UUID = UUID(),
        name: String,
        days: Set<Weekday>,
        times: Set<DoseTime>,
        monthlyCost: Double = 0.0,
        nextRefillDate: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.days = days
        self.times = times
        self.monthlyCost = monthlyCost
        self.nextRefillDate = nextRefillDate
    }

    enum CodingKeys: String, CodingKey {
        case id, name, days, times, monthlyCost, nextRefillDate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        days = try container.decode(Set<Weekday>.self, forKey: .days)
        times = try container.decode(Set<DoseTime>.self, forKey: .times)
        monthlyCost = try container.decodeIfPresent(Double.self, forKey: .monthlyCost) ?? 0.0
        nextRefillDate = try container.decodeIfPresent(Date.self, forKey: .nextRefillDate)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(days, forKey: .days)
        try container.encode(times, forKey: .times)
        try container.encode(monthlyCost, forKey: .monthlyCost)
        try container.encodeIfPresent(nextRefillDate, forKey: .nextRefillDate)
    }

    var frequencyLabel: String {
        times.isEmpty ? "Not scheduled" : "\(times.count)x daily"
    }

    var daysLabel: String {
        if days.isEmpty {
            return "Not scheduled"
        }
        return days.count == Weekday.allCases.count ? "Every day" : days.sorted { $0.calendarValue < $1.calendarValue }.map(\.shortName).joined(separator: " · ")
    }

    var formattedMonthlyCost: String {
        monthlyCost.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }

    var isACAPreventive: Bool {
        ACAPreventiveDatabase.isACAPreventive(name: name)
    }
}

struct ManualDoseEntry: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var doseTime: DoseTime
    var scheduledFor: Date
    var isTaken: Bool
}

struct DoseLog: Identifiable, Codable, Equatable {
    let id: UUID
    let medicationID: UUID
    let doseTime: DoseTime
    let takenAt: Date
}

struct ScheduledDose: Identifiable {
    let medication: Medication
    let time: DoseTime

    var id: String {
        "\(medication.id.uuidString)-\(time.rawValue)"
    }
}

public enum DoseTime: String, CaseIterable, Identifiable, Hashable, Codable {
    case morning
    case afternoon
    case night

    public var id: String { rawValue }

    public var title: String {
        rawValue.capitalized
    }

    public var symbol: String {
        switch self {
        case .morning: "sunrise.fill"
        case .afternoon: "sun.max.fill"
        case .night: "moon.stars.fill"
        }
    }

    public var hour: Int {
        switch self {
        case .morning: 8
        case .afternoon: 13
        case .night: 20
        }
    }

    public var minute: Int { 0 }

    public var sortOrder: Int { hour }

    public var displayTime: String {
        DateComponents(hour: hour, minute: minute).date?.formatted(date: .omitted, time: .shortened) ?? ""
    }
}

enum Weekday: Int, CaseIterable, Identifiable, Hashable, Codable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday

    var id: Int { rawValue }
    var calendarValue: Int { rawValue }

    var shortName: String {
        switch self {
        case .sunday: "S"
        case .monday: "M"
        case .tuesday: "T"
        case .wednesday: "W"
        case .thursday: "T"
        case .friday: "F"
        case .saturday: "S"
        }
    }

    var accessibilityName: String {
        switch self {
        case .sunday: "Sunday"
        case .monday: "Monday"
        case .tuesday: "Tuesday"
        case .wednesday: "Wednesday"
        case .thursday: "Thursday"
        case .friday: "Friday"
        case .saturday: "Saturday"
        }
    }

    static var today: Weekday {
        Weekday(rawValue: Calendar.current.component(.weekday, from: .now)) ?? .monday
    }

    static func from(date: Date) -> Weekday {
        Weekday(rawValue: Calendar.current.component(.weekday, from: date)) ?? .monday
    }
}

enum MedicationStore {
    static func load<T: Decodable>(_ type: T.Type, key: String) -> T where T: RangeReplaceableCollection {
        guard let data = UserDefaults.standard.data(forKey: key),
              let value = try? JSONDecoder().decode(T.self, from: data) else {
            return T()
        }
        return value
    }

    static func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}

struct CardPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.easeInOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SquareDepthButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .brightness(configuration.isPressed ? -0.04 : 0)
            .shadow(
                color: .black.opacity(configuration.isPressed ? 0.32 : 0.5),
                radius: configuration.isPressed ? 4 : 12,
                x: 0,
                y: configuration.isPressed ? 2 : 8
            )
            .shadow(
                color: .black.opacity(configuration.isPressed ? 0.2 : 0.3),
                radius: configuration.isPressed ? 1.5 : 3,
                x: 0,
                y: configuration.isPressed ? 1 : 2
            )
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

#Preview {
    ContentView()
}
