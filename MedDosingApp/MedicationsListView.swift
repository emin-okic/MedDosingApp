import SwiftUI

struct MedicationsListView: View {
    let medications: [Medication]
    let totalMedicationCount: Int
    let searchText: String
    let onSelectMedication: (Medication) -> Void
    let onDeleteMedication: (Medication) -> Void
    let onAddMedication: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if totalMedicationCount == 0 {
                emptyStateView
            } else if medications.isEmpty {
                noSearchResultsView
            } else {
                headerRow

                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(spacing: 8) {
                        ForEach(medications) { medication in
                            MedicationCompactRow(
                                medication: medication,
                                onTap: {
                                    onSelectMedication(medication)
                                },
                                onDelete: {
                                    onDeleteMedication(medication)
                                }
                            )
                        }
                    }
                    .padding(.trailing, 2)
                }
                .scrollBounceBehavior(.basedOnSize)

                addAnotherButton
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            Color(red: 0.07, green: 0.12, blue: 0.18).opacity(0.95),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.11), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.32), radius: 14, x: 0, y: 6)
    }

    private var headerRow: some View {
        HStack(spacing: 8) {
            Text("All Medications")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

            Spacer()

            Text("\(medications.count)")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(Color.mint, in: Capsule())
        }
        .padding(.horizontal, 2)
    }

    private var addAnotherButton: some View {
        Button(action: onAddMedication) {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle.fill")
                Text("Add another medication")
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(.mint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(.mint.opacity(0.32), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(.mint.opacity(0.15))
                    .frame(width: 72, height: 72)
                Image(systemName: "pills.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.mint)
            }

            VStack(spacing: 6) {
                Text("No Medications Yet")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("Add your medications to receive reminders, track daily doses, and monitor monthly costs.")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
            }

            Button(action: onAddMedication) {
                Label("Add Your First Medication", systemImage: "plus")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.mint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 12)
    }

    private var noSearchResultsView: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.title)
                .foregroundStyle(.white.opacity(0.5))
            Text("No medications match '\(searchText)'")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text("Check the spelling or tap '+' to add this medication.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 16)
    }
}

private struct MedicationCompactRow: View {
    let medication: Medication
    let onTap: () -> Void
    let onDelete: () -> Void

    private var orderedDoseTimes: [DoseTime] {
        DoseTime.allCases.filter { medication.times.contains($0) }
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 11) {
                Image(systemName: "pill.fill")
                    .font(.subheadline)
                    .foregroundStyle(.mint)
                    .frame(width: 34, height: 34)
                    .background(.mint.opacity(0.16), in: Circle())
                    .overlay(Circle().stroke(.mint.opacity(0.28), lineWidth: 1))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(medication.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        if medication.isACAPreventive {
                            HStack(spacing: 3) {
                                Image(systemName: "shield.checkmark.fill")
                                    .font(.system(size: 8))
                                Text("ACA $0")
                                    .font(.system(size: 9, weight: .bold))
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(.mint.opacity(0.2), in: Capsule())
                            .foregroundStyle(.mint)
                        }
                    }

                    HStack(spacing: 5) {
                        if !orderedDoseTimes.isEmpty {
                            HStack(spacing: 3) {
                                ForEach(orderedDoseTimes) { time in
                                    Image(systemName: time.symbol)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.mint.opacity(0.9))
                                }
                            }
                        }

                        Text("\(medication.frequencyLabel) • \(medication.daysLabel)")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white.opacity(0.75))
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 7) {
                    Text(medication.formattedMonthlyCost + "/mo")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(.white.opacity(0.10), in: Capsule())
                        .foregroundStyle(medication.monthlyCost == 0 ? .mint : .white)

                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(.white.opacity(0.09), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(action: onTap) {
                Label("Edit Medication", systemImage: "pencil")
            }

            Button(role: .destructive, action: onDelete) {
                Label("Delete", systemImage: "trash")
            }
        }
        .accessibilityLabel("\(medication.name), \(medication.frequencyLabel), \(medication.daysLabel), monthly cost \(medication.formattedMonthlyCost)")
    }
}
