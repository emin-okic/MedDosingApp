import SwiftUI

// MARK: - Shared GoodRx Overlay Container

struct GoodRxDropdownOverlayContainer<Content: View>: View {
    let title: String
    let subtitle: String?
    let onDismiss: () -> Void
    @ViewBuilder let content: Content

    init(
        title: String,
        subtitle: String? = nil,
        onDismiss: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.onDismiss = onDismiss
        self.content = content()
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.48)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    onDismiss()
                }
                .transition(.opacity)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Dismiss \(title.lowercased())")

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)

                        if let subtitle, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.65))
                        }
                    }

                    Spacer(minLength: 8)

                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(width: 30, height: 30)
                            .background(.white.opacity(0.08), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }

                content
            }
            .padding(20)
            .background(
                Color(red: 0.07, green: 0.12, blue: 0.18),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.16), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.55), radius: 28, x: 0, y: 14)
            .padding(.horizontal, 20)
            .onTapGesture {
                // Absorb taps inside the card so only outside taps dismiss.
            }
            .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .center)))
        }
        .zIndex(50)
    }
}

// MARK: - Medication Quick-Pick Overlay

struct MedicationQuickPickOverlay: View {
    let selectedName: String
    let onSelectDrug: (PrescriptionDrug) -> Void
    let onSelectACA: (ACAPreventiveMedication) -> Void
    let onDismiss: () -> Void

    var body: some View {
        GoodRxDropdownOverlayContainer(
            title: "Select medication",
            subtitle: "Choose a common prescription or type your own",
            onDismiss: onDismiss
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    sectionHeader("Common Medications")
                    ForEach(PrescriptionDrugDatabase.commonRxDrugs.prefix(5)) { drug in
                        drugOptionRow(drug: drug)
                    }

                    sectionHeader("ADHD")
                    ForEach(PrescriptionDrugDatabase.adhdDrugs.prefix(5)) { drug in
                        drugOptionRow(drug: drug)
                    }

                    sectionHeader("ACA $0 Preventive")
                    ForEach(ACAPreventiveDatabase.medications.prefix(4)) { aca in
                        acaOptionRow(aca: aca)
                    }
                }
            }
            .frame(maxHeight: 340)
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .heavy))
            .tracking(0.8)
            .foregroundStyle(.mint)
            .padding(.top, 2)
    }

    private func drugOptionRow(drug: PrescriptionDrug) -> some View {
        let isSelected = selectedName.localizedCaseInsensitiveCompare(drug.name) == .orderedSame
        let copay = drug.estimatePrice(plan: InsurancePlanStore.getActivePlan()).copay

        return Button {
            onSelectDrug(drug)
            onDismiss()
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(drug.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(drug.category) • \(drug.subcategory)")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(copay, format: .currency(code: Locale.current.currency?.identifier ?? "USD"))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(drug.isACAPreventive ? .mint : .white.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.08), in: Capsule())

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(isSelected ? .mint : .white.opacity(0.28))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? Color.mint : Color.white.opacity(0.1), lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func acaOptionRow(aca: ACAPreventiveMedication) -> some View {
        let isSelected = selectedName.localizedCaseInsensitiveCompare(aca.name) == .orderedSame

        return Button {
            onSelectACA(aca)
            onDismiss()
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(aca.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("ACA Preventive • \(aca.category)")
                        .font(.caption2)
                        .foregroundStyle(.mint.opacity(0.9))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text("$0.00")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.mint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.mint.opacity(0.16), in: Capsule())

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.body)
                    .foregroundStyle(isSelected ? .mint : .white.opacity(0.28))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? Color.mint : Color.white.opacity(0.1), lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Monthly Cost Picker Overlay

struct MonthlyCostPickerOverlay: View {
    @Binding var monthlyCost: Double
    let isACAPreventive: Bool
    let onChooseCustom: () -> Void
    let onDismiss: () -> Void

    private let presets: [Double] = [0.0, 5.0, 10.0, 20.0, 50.0]

    var body: some View {
        GoodRxDropdownOverlayContainer(
            title: "Monthly cost",
            subtitle: isACAPreventive ? "ACA Preventive drugs are typically $0 copay" : "Select your estimated monthly out-of-pocket cost",
            onDismiss: onDismiss
        ) {
            VStack(spacing: 8) {
                ForEach(presets, id: \.self) { amount in
                    let isSelected = abs(monthlyCost - amount) < 0.001
                    Button {
                        monthlyCost = amount
                        onDismiss()
                    } label: {
                        HStack {
                            Text(
                                amount == 0
                                    ? "$0.00 (Free)"
                                    : "\(amount.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))) / mo"
                            )
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)

                            Spacer()

                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isSelected ? .mint : .white.opacity(0.28))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? Color.mint : Color.white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    onDismiss()
                    onChooseCustom()
                } label: {
                    HStack {
                        Label("Enter custom amount...", systemImage: "pencil")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.mint)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.mint.opacity(0.8))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(.mint.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(.mint.opacity(0.28), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Refill Reminder Picker Overlay

struct RefillReminderPickerOverlay: View {
    @Binding var nextRefillDate: Date?
    let onChooseCustomDate: () -> Void
    let onDismiss: () -> Void

    private let dayOffsets = [14, 30, 60, 90]

    private func isOffsetSelected(_ daysAhead: Int) -> Bool {
        guard let nextRefillDate,
              let target = Calendar.current.date(byAdding: .day, value: daysAhead, to: .now) else {
            return false
        }
        return Calendar.current.isDate(nextRefillDate, inSameDayAs: target)
    }

    var body: some View {
        GoodRxDropdownOverlayContainer(
            title: "Refill reminder",
            subtitle: "Track when you'll need your next pharmacy pickup",
            onDismiss: onDismiss
        ) {
            VStack(spacing: 8) {
                Button {
                    nextRefillDate = nil
                    onDismiss()
                } label: {
                    HStack {
                        Text("Off")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Spacer()
                        Image(systemName: nextRefillDate == nil ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(nextRefillDate == nil ? .mint : .white.opacity(0.28))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        nextRefillDate == nil ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(nextRefillDate == nil ? Color.mint : Color.white.opacity(0.12), lineWidth: nextRefillDate == nil ? 1.5 : 1)
                    )
                }
                .buttonStyle(.plain)

                ForEach(dayOffsets, id: \.self) { daysAhead in
                    let isSelected = isOffsetSelected(daysAhead)
                    Button {
                        nextRefillDate = Calendar.current.date(byAdding: .day, value: daysAhead, to: .now)
                        onDismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("In \(daysAhead) days")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                if let date = Calendar.current.date(byAdding: .day, value: daysAhead, to: .now) {
                                    Text(date.formatted(.dateTime.month(.abbreviated).day().year()))
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                            }
                            Spacer()
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isSelected ? .mint : .white.opacity(0.28))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(
                            isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? Color.mint : Color.white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    onDismiss()
                    onChooseCustomDate()
                } label: {
                    HStack {
                        Label("Choose custom date...", systemImage: "calendar")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.mint)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.mint.opacity(0.8))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(.mint.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(.mint.opacity(0.28), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Daily Frequency Picker Overlay

struct DailyFrequencyPickerOverlay: View {
    @Binding var selectedFrequency: Int
    @Binding var selectedTimes: Set<DoseTime>
    let onDismiss: () -> Void

    private func subtitle(for count: Int) -> String {
        switch count {
        case 1: return "Once per day"
        case 2: return "Twice per day"
        default: return "Three times per day"
        }
    }

    var body: some View {
        GoodRxDropdownOverlayContainer(
            title: "Daily frequency",
            subtitle: "How many times a day do you take this?",
            onDismiss: onDismiss
        ) {
            VStack(spacing: 10) {
                ForEach(1...3, id: \.self) { count in
                    let isSelected = selectedFrequency == count
                    Button {
                        selectedFrequency = count
                        selectedTimes = Set(DoseTime.allCases.prefix(count))
                        onDismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(count)x daily")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                Text(subtitle(for: count))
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
                        .background(
                            isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(isSelected ? Color.mint : Color.white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Days of Week Multi-Select Overlay

struct WeekdayPickerOverlay: View {
    @Binding var selectedDays: Set<Weekday>
    let onDismiss: () -> Void

    private let weekdaySet: Set<Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
    private let weekendSet: Set<Weekday> = [.saturday, .sunday]

    var body: some View {
        GoodRxDropdownOverlayContainer(
            title: "Days of week",
            subtitle: "Select all days you take this medication",
            onDismiss: onDismiss
        ) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(spacing: 8) {
                    presetRow(title: "No days", isSelected: selectedDays.isEmpty) {
                        selectedDays = []
                    }
                    presetRow(title: "Every day", isSelected: selectedDays.count == Weekday.allCases.count) {
                        selectedDays = Set(Weekday.allCases)
                    }
                    presetRow(title: "Weekdays (Mon–Fri)", isSelected: selectedDays == weekdaySet) {
                        selectedDays = weekdaySet
                    }
                    presetRow(title: "Weekends (Sat–Sun)", isSelected: selectedDays == weekendSet) {
                        selectedDays = weekendSet
                    }
                }

                Divider()
                    .overlay(Color.white.opacity(0.1))

                VStack(alignment: .leading, spacing: 8) {
                    Text("CUSTOM DAYS")
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.6))

                    HStack(spacing: 6) {
                        ForEach(Weekday.allCases) { day in
                            let isSelected = selectedDays.contains(day)
                            Button {
                                withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                                    toggle(day)
                                }
                            } label: {
                                Text(day.shortName)
                                    .font(.caption.weight(.bold))
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(
                                        isSelected ? Color.mint : Color.white.opacity(0.08),
                                        in: Circle()
                                    )
                                    .foregroundStyle(isSelected ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white)
                                    .overlay(
                                        Circle()
                                            .stroke(isSelected ? Color.mint : Color.white.opacity(0.16), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(day.accessibilityName)
                            .accessibilityValue(isSelected ? "Selected" : "Not selected")
                        }
                    }
                }

                Button(action: onDismiss) {
                    Text("Done")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color.mint, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .sensoryFeedback(.selection, trigger: selectedDays)
    }

    private func presetRow(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                action()
            }
        } label: {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? .mint : .white.opacity(0.28))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(
                isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? Color.mint : Color.white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ day: Weekday) {
        if selectedDays.contains(day) {
            selectedDays.remove(day)
        } else {
            selectedDays.insert(day)
        }
    }
}
