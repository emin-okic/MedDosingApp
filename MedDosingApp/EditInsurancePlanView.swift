import SwiftUI

/// View to view, edit, activate, or delete an existing insurance plan.
struct EditInsurancePlanView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State var plan: InsurancePlan
    let onSave: (InsurancePlan) -> Void
    let onDelete: (InsurancePlan) -> Void
    let onSyncPrices: (InsurancePlan) -> Void
    
    @State private var showingDeleteAlert: Bool = false
    @State private var showingSyncConfirmation: Bool = false
    @State private var syncSummaryMessage: String?
    @State private var isSyncing: Bool = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        statusBanner
                        overviewCard
                        copayBreakdownCard
                        actionButtonsSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Edit Insurance Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundStyle(.mint)
                }
                
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(plan)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(.mint)
                }
            }
            .alert("Delete Insurance Plan?", isPresented: $showingDeleteAlert) {
                Button("Delete Plan", role: .destructive) {
                    onDelete(plan)
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Are you sure you want to delete \(plan.planName)? This action cannot be undone.")
            }
        }
    }
    
    // MARK: - Subviews
    
    private var statusBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: plan.isActive ? "checkmark.shield.fill" : "shield.slash")
                .font(.system(size: 24))
                .foregroundStyle(plan.isActive ? .mint : .white.opacity(0.4))
            
            VStack(alignment: .leading, spacing: 2) {
                Text(plan.isActive ? "Active Insurance Plan" : "Inactive Plan")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                
                Text(plan.isActive
                     ? "This plan's copays are applied to your logged medications."
                     : "Tap the switch below to apply this plan's copays.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
            }
            
            Spacer()
            
            Toggle("", isOn: $plan.isActive)
                .labelsHidden()
                .tint(.mint)
                .onChange(of: plan.isActive) { _, newValue in
                    if newValue {
                        onSyncPrices(plan)
                    }
                }
        }
        .padding(16)
        .background(
            plan.isActive ? Color.mint.opacity(0.12) : Color.white.opacity(0.06),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(plan.isActive ? Color.mint.opacity(0.3) : Color.white.opacity(0.1), lineWidth: 1)
        )
    }
    
    private var overviewCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Plan Information")
                .font(.caption.weight(.bold))
                .foregroundStyle(.mint)
                .textCase(.uppercase)
                .tracking(1)
            
            VStack(alignment: .leading, spacing: 6) {
                Text("Insurance Carrier")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.6))
                
                TextField("Insurance Name", text: $plan.insuranceName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            
            VStack(alignment: .leading, spacing: 6) {
                Text("Plan Name")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.6))
                
                TextField("Plan Name", text: $plan.planName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            
            HStack(spacing: 12) {
                infoBadge(title: "Metal Tier", value: plan.metalLevel)
                infoBadge(title: "Type", value: plan.planType)
                if !plan.planId.isEmpty {
                    infoBadge(title: "Plan ID", value: String(plan.planId.prefix(10)))
                }
            }
        }
        .padding(18)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        )
    }
    
    private func infoBadge(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
    
    private var copayBreakdownCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Medication Copay Tiers")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.mint)
                    .textCase(.uppercase)
                    .tracking(1)
                
                Spacer()
                
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 10))
                    Text("ACA $0 Mandate")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(.mint)
            }
            
            Text("Logged medications are automatically updated to these copays. Any $0 preventive medication is preserved at $0 copay.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
            
            Divider()
                .overlay(.white.opacity(0.1))
            
            // Generic Drugs Copay Editor
            copayRow(
                title: "Generic Drugs Copay",
                subtitle: "Most commonly prescribed medications",
                amount: $plan.genericCopay
            )
            
            // Preferred Brand Copay Editor
            copayRow(
                title: "Preferred Brand Copay",
                subtitle: "Brand-name drugs without generic alternatives",
                amount: $plan.preferredBrandCopay
            )
            
            // Non-Preferred Brand Copay Editor
            copayRow(
                title: "Non-Preferred Brand Copay",
                subtitle: "Higher-tier brand medications",
                amount: $plan.nonPreferredBrandCopay
            )
            
            // Specialty Drugs Copay Editor
            copayRow(
                title: "Specialty Drugs Copay",
                subtitle: "Biologics and complex therapies",
                amount: $plan.specialtyCopay
            )
        }
        .padding(18)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        )
    }
    
    private func copayRow(title: String, subtitle: String, amount: Binding<Double>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.5))
            }
            
            Spacer()
            
            HStack(spacing: 4) {
                Text("$")
                    .font(.body.weight(.bold))
                    .foregroundStyle(.mint)
                
                TextField("0", value: amount, format: .number)
                    .keyboardType(.decimalPad)
                    .font(.body.weight(.bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 55)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(.white.opacity(0.1), lineWidth: 1)
            )
        }
        .padding(.vertical, 4)
    }
    
    private var actionButtonsSection: some View {
        VStack(spacing: 12) {
            // Sync Button
            Button {
                onSyncPrices(plan)
                showingSyncConfirmation = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 14, weight: .bold))
                    Text("Sync All Medication Prices")
                        .font(.subheadline.weight(.bold))
                }
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(.mint.opacity(0.2), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.mint.opacity(0.4), lineWidth: 1)
                )
                .foregroundStyle(.mint)
            }
            .buttonStyle(.plain)
            
            if showingSyncConfirmation {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.mint)
                    Text("Medication prices synced! $0 copay drugs kept at $0.")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.mint)
                }
                .transition(.opacity)
            }
            
            // Delete Button
            Button(role: .destructive) {
                showingDeleteAlert = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 14))
                    Text("Delete Insurance Plan")
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.red.opacity(0.25), lineWidth: 1)
                )
                .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
    }
}
