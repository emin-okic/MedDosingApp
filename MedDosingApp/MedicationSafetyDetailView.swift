//
//  MedicationSafetyDetailView.swift
//  MedDosingApp
//
//  Created for FDA Drug Enforcement Recalls & Warnings
//

import SwiftUI

struct MedicationSafetyDetailView: View {
    @Environment(\.dismiss) private var dismiss

    let medication: Medication
    var onUpdateMedication: ((Medication) -> Void)?

    @State private var safetyReport: MedicationSafetyReport?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var selectedTab = 0

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        medicationHeaderCard

                        if isLoading {
                            loadingCard
                        } else if let report = safetyReport {
                            recallSummaryBanner(report: report)

                            Picker("View Mode", selection: $selectedTab) {
                                Text("Recalls").tag(0)
                                Text("Warnings").tag(1)
                                Text("Adverse Events").tag(2)
                            }
                            .pickerStyle(.segmented)
                            .padding(.vertical, 4)

                            if selectedTab == 0 {
                                recallsSection(report: report)
                            } else if selectedTab == 1 {
                                warningsSection(report: report)
                            } else {
                                adverseEventsSection(report: report)
                            }

                            fdaDisclaimerFootnote
                        } else if let error = errorMessage {
                            errorCard(message: error)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Safety & Recalls")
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

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task {
                            await refreshData()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.mint)
                    }
                    .disabled(isLoading)
                    .accessibilityLabel("Refresh FDA safety data")
                }
            }
            .task {
                await loadSafetyData()
            }
        }
        .tint(.mint)
        .preferredColorScheme(.dark)
    }

    // MARK: - Medication Header

    private var medicationHeaderCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(medication.name)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)

                    if let subtitle = medication.standardizedSubtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }

                Spacer()

                if medication.isACAPreventive {
                    HStack(spacing: 4) {
                        Image(systemName: "shield.checkmark.fill")
                            .font(.system(size: 10))
                        Text("$0 ACA")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.mint.opacity(0.2), in: Capsule())
                    .foregroundStyle(Color.mint)
                }
            }

            Divider()
                .background(.white.opacity(0.12))

            HStack(spacing: 16) {
                Label {
                    Text(medication.frequencyLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                } icon: {
                    Image(systemName: "clock.fill")
                        .font(.caption)
                        .foregroundStyle(.mint)
                }

                Label {
                    Text(medication.daysLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.9))
                } icon: {
                    Image(systemName: "calendar")
                        .font(.caption)
                        .foregroundStyle(.mint)
                }

                Spacer()

                if let date = safetyReport?.lastChecked {
                    Text("Checked \(date.formatted(date: .numeric, time: .shortened))")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color(red: 0.10, green: 0.18, blue: 0.24), Color(red: 0.06, green: 0.11, blue: 0.16)],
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

    // MARK: - Recall Summary Banner

    private func recallSummaryBanner(report: MedicationSafetyReport) -> some View {
        let hasActive = report.hasActiveRecall

        return HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(hasActive ? Color.red.opacity(0.2) : Color.mint.opacity(0.18))
                    .frame(width: 44, height: 44)
                Image(systemName: hasActive ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                    .font(.title3)
                    .foregroundStyle(hasActive ? Color.red : Color.mint)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(hasActive ? "Active FDA Recall Notice" : "No Active Recalls Found")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(hasActive ? Color.red : Color.mint)

                Text(hasActive ? "\(report.activeRecalls.count) ongoing enforcement recall(s) reported" : "Verified with OpenFDA Drug Enforcement database")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.8))
            }

            Spacer()
        }
        .padding(16)
        .background(
            (hasActive ? Color.red.opacity(0.1) : Color.mint.opacity(0.08)),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(hasActive ? Color.red.opacity(0.35) : Color.mint.opacity(0.25), lineWidth: 1)
        )
    }

    // MARK: - Recalls Tab

    private func recallsSection(report: MedicationSafetyReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("FDA Enforcement Recalls", systemImage: "bell.badge.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Text("\(report.recalls.count) Total")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
            }

            if report.hasActiveRecall {
                actionableRecallAdviceCard
            }

            if report.recalls.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(.mint)
                        .padding(.top, 12)
                    Text("No Recalls Found for this Medication")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("The FDA Drug Enforcement database reports no active or historic recalls for this product.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                ForEach(report.recalls) { recall in
                    recallCard(recall)
                }
            }
        }
    }

    private var actionableRecallAdviceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "info.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
                Text("Recommended Action")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
            }

            Text("1. Check your bottle's lot number and expiry date against affected lots below.\n2. Do not abruptly stop taking prescribed medication without consulting your doctor or pharmacist.\n3. Contact your pharmacy to discuss safe replacement or alternative therapies.")
                .font(.caption)
                .lineSpacing(3)
                .foregroundStyle(.white.opacity(0.9))
        }
        .padding(14)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.orange.opacity(0.3), lineWidth: 1)
        )
    }

    private func recallCard(_ recall: OpenFDARecall) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(recall.severity.badgeText)
                            .font(.system(size: 11, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(recall.isOngoing ? Color.red.opacity(0.2) : Color.white.opacity(0.12), in: Capsule())
                            .foregroundStyle(recall.isOngoing ? Color.red : .white)

                        Text(recall.status.capitalized)
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(recall.isOngoing ? Color.orange.opacity(0.2) : Color.mint.opacity(0.15), in: Capsule())
                            .foregroundStyle(recall.isOngoing ? Color.orange : Color.mint)

                        Spacer()

                        Text(recall.formattedDate)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white.opacity(0.6))
                    }

                    Text(recall.recallNumber)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white.opacity(0.7))
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Reason for Recall")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.mint)
                    .textCase(.uppercase)

                Text(recall.reasonForRecall)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
            }

            if let code = recall.codeInfo, !code.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Affected Code / Lot Numbers")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white.opacity(0.6))
                        .textCase(.uppercase)

                    Text(code)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }

            if let firm = recall.recallingFirm, !firm.isEmpty {
                HStack {
                    Text("Recalling Firm:")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.55))
                    Text(firm)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }

            if let dist = recall.distributionPattern, !dist.isEmpty {
                HStack(alignment: .top) {
                    Text("Distribution:")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.55))
                    Text(dist)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
        }
        .padding(16)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(recall.isOngoing ? Color.red.opacity(0.3) : .white.opacity(0.08), lineWidth: 1)
        )
    }

    // MARK: - Warnings Tab

    private func warningsSection(report: MedicationSafetyReport) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            if let warnings = report.warningsInfo, warnings.hasAnyWarning {
                // Boxed Warning (Black Box Warning)
                if !warnings.boxedWarnings.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.octagon.fill")
                                .font(.title3)
                                .foregroundStyle(.red)
                            Text("FDA Boxed Warning")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.red)
                        }

                        ForEach(warnings.boxedWarnings, id: \.self) { text in
                            Text(text)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.95))
                                .lineSpacing(2.5)
                        }
                    }
                    .padding(16)
                    .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.red.opacity(0.4), lineWidth: 1.5)
                    )
                }

                // General Warnings
                if !warnings.generalWarnings.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Warnings & Precautions", systemImage: "exclamationmark.circle.fill")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.mint)

                        ForEach(warnings.generalWarnings, id: \.self) { item in
                            Text(item)
                                .font(.caption)
                                .lineSpacing(2.5)
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    .padding(16)
                    .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(.white.opacity(0.08), lineWidth: 1)
                    )
                }

                // Do Not Use
                if !warnings.doNotUse.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Do Not Use If", systemImage: "xmark.octagon.fill")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.orange)

                        ForEach(warnings.doNotUse, id: \.self) { item in
                            Text(item)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                    .padding(16)
                    .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.orange.opacity(0.25), lineWidth: 1)
                    )
                }

                // Indications & Usage
                if !warnings.indicationsAndUsage.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Indications & Usage", systemImage: "info.circle.fill")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)

                        ForEach(warnings.indicationsAndUsage, id: \.self) { item in
                            Text(item)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.85))
                        }
                    }
                    .padding(16)
                    .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 34))
                        .foregroundStyle(.mint)
                        .padding(.top, 12)
                    Text("No Specific FDA Warnings Found")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Standard drug safety guidance applies. Always consult your prescribing doctor or pharmacist regarding side effects and drug interactions.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
    }

    // MARK: - Adverse Events Tab

    private func adverseEventsSection(report: MedicationSafetyReport) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Patient-Reported Adverse Reactions", systemImage: "heart.text.square.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                Text("FAERS Database")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.mint.opacity(0.2), in: Capsule())
                    .foregroundStyle(Color.mint)
            }

            Text("Most frequently reported adverse events in the FDA Adverse Event Reporting System (FAERS). Reports reflect observed events submitted by clinicians and patients.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))

            if report.topReactions.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "cross.case.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(.mint)
                        .padding(.top, 12)
                    Text("No Adverse Event Reports Found")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(Array(report.topReactions.enumerated()), id: \.element.id) { index, reaction in
                        HStack {
                            Text("\(index + 1).")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.mint)
                                .frame(width: 20, alignment: .leading)

                            Text(reaction.formattedTerm)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)

                            Spacer()

                            Text(reaction.formattedCount)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white.opacity(0.75))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.white.opacity(0.08), in: Capsule())
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: - Loading & Error States

    private var loadingCard: some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(.mint)
                .scaleEffect(1.2)
            Text("Checking OpenFDA Drug Safety & Recalls...")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func errorCard(message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 32))
                .foregroundStyle(.orange)
            Text("Unable to Connect to OpenFDA")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
            Text(message)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
            Button("Try Again") {
                Task {
                    await refreshData()
                }
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.mint, in: Capsule())
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var fdaDisclaimerFootnote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("FDA Source & Medical Disclaimer")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.6))
                .textCase(.uppercase)

            Text("Data sourced directly from official FDA Drug Enforcement and FAERS APIs (open.fda.gov). This information is for general educational awareness only and does not substitute professional medical diagnosis, advice, or treatment. Always consult your physician or pharmacist regarding dosage changes or medication discontinuation.")
                .font(.system(size: 11))
                .lineSpacing(2)
                .foregroundStyle(.white.opacity(0.5))
        }
        .padding(.top, 8)
    }

    // MARK: - Actions

    private func loadSafetyData() async {
        isLoading = true
        errorMessage = nil

        let report = await OpenFDAService.shared.fetchFullSafetyReport(
            medicationID: medication.id,
            medicationName: medication.name,
            genericName: medication.genericName,
            brandName: medication.brandName
        )

        safetyReport = report
        isLoading = false

        // If active recall status changed on medication, notify parent
        if medication.hasActiveRecall != report.hasActiveRecall {
            var updated = medication
            updated.hasActiveRecall = report.hasActiveRecall
            updated.lastRecallCheck = report.lastChecked
            onUpdateMedication?(updated)
        }
    }

    private func refreshData() async {
        isLoading = true
        errorMessage = nil
        await loadSafetyData()
    }
}
