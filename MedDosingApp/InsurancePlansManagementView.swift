import SwiftUI

/// Main screen to manage health insurance plans.
/// Allows creating, editing, activating, and deleting plans.
/// Automatically updates logged medication prices when an insurance plan is applied.
struct InsurancePlansManagementView: View {
    @Environment(\.dismiss) private var dismiss
    
    @Binding var medications: [Medication]
    
    @State private var plans: [InsurancePlan] = InsurancePlanStore.loadPlans()
    @State private var showingAddSheet: Bool = false
    @State private var selectedPlanToEdit: InsurancePlan?
    @State private var syncAlertMessage: String?
    @State private var showingSyncAlert: Bool = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        heroCard
                        
                        if plans.isEmpty {
                            emptyStateView
                        } else {
                            plansListSection
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Insurance Plans")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .foregroundStyle(.mint)
                }
                
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingAddSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                            Text("Add Plan")
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.mint)
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) {
                AddInsurancePlanView { newPlan in
                    addPlan(newPlan)
                }
            }
            .sheet(item: $selectedPlanToEdit) { plan in
                EditInsurancePlanView(
                    plan: plan,
                    onSave: { updatedPlan in
                        updatePlan(updatedPlan)
                    },
                    onDelete: { planToDelete in
                        deletePlan(planToDelete)
                    },
                    onSyncPrices: { planToSync in
                        applyPlanPricing(planToSync)
                    }
                )
            }
            .alert("Medication Prices Updated", isPresented: $showingSyncAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(syncAlertMessage ?? "Prices synced with insurance plan.")
            }
        }
    }
    
    // MARK: - Subviews
    
    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "cross.case.fill")
                    .foregroundStyle(.mint)
                    .font(.system(size: 18))
                
                Text("Prescription Coverage")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.mint)
                    .textCase(.uppercase)
                    .tracking(1)
                
                Spacer()
                
                if let active = plans.first(where: { $0.isActive }) {
                    Text(active.isUninsured ? "Cash" : active.metalLevel)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.mint.opacity(0.2), in: Capsule())
                        .foregroundStyle(.mint)
                }
            }
            
            if let active = plans.first(where: { $0.isActive }) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(active.planName)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                    
                    Text(active.insuranceName)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
                
                HStack(spacing: 12) {
                    statPill(label: "Generic Copay", value: active.formattedGenericCopay)
                    statPill(label: "Brand Copay", value: active.formattedBrandCopay)
                    statPill(label: "ACA Preventive", value: "$0 Copay")
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("No Active Insurance Plan")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                    
                    Text("Add insurance or choose Uninsured to use cash and coupon prices for your prescriptions.")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .padding(20)
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        )
    }
    
    private func statPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.mint)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "shield.dashed")
                .font(.system(size: 44))
                .foregroundStyle(.white.opacity(0.3))
                .padding(.top, 20)
            
            Text("No Insurance Plans Yet")
                .font(.headline)
                .foregroundStyle(.white)
            
            Text("Connect your health insurance plan to instantly sync your logged medications to your copay tiers.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
            
            Button {
                showingAddSheet = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                    Text("Add Insurance Plan")
                }
                .font(.subheadline.weight(.bold))
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(.mint, in: Capsule())
                .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
    
    private var plansListSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Saved Plans (\(plans.count))")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                
                Spacer()
                
                Text("Tap to edit • Checkmark to activate")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.5))
            }
            
            ForEach(plans) { plan in
                planRow(plan)
            }
        }
    }
    
    private func planRow(_ plan: InsurancePlan) -> some View {
        Button {
            selectedPlanToEdit = plan
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    // Active Radio Button
                    Button {
                        activatePlan(plan)
                    } label: {
                        Image(systemName: plan.isActive ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20))
                            .foregroundStyle(plan.isActive ? .mint : .white.opacity(0.3))
                    }
                    .buttonStyle(.plain)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(plan.insuranceName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.mint)
                        
                        Text(plan.planName)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }
                    
                    Spacer()
                    
                    // Metal badge
                    Text(plan.isUninsured ? "Cash" : plan.metalLevel)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.white.opacity(0.08), in: Capsule())
                        .foregroundStyle(.white.opacity(0.9))
                }
                
                HStack(spacing: 8) {
                    miniBadge(title: "Generic", value: plan.formattedGenericCopay, highlight: true)
                    miniBadge(title: "Brand", value: plan.formattedBrandCopay, highlight: false)
                    
                    Spacer()
                    
                    // Trailing edit chevron
                    Image(systemName: "pencil.circle")
                        .font(.system(size: 16))
                        .foregroundStyle(.white.opacity(0.4))
                }
            }
            .padding(16)
            .background(
                plan.isActive ? Color.white.opacity(0.09) : Color.white.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(
                        plan.isActive ? Color.mint.opacity(0.4) : Color.white.opacity(0.08),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                activatePlan(plan)
            } label: {
                Label(plan.isActive ? "Active Plan" : "Set as Active Plan", systemImage: "checkmark.shield")
            }
            
            Button {
                selectedPlanToEdit = plan
            } label: {
                Label("Edit Plan", systemImage: "pencil")
            }
            
            Button(role: .destructive) {
                deletePlan(plan)
            } label: {
                Label("Delete Plan", systemImage: "trash")
            }
        }
    }
    
    private func miniBadge(title: String, value: String, highlight: Bool) -> some View {
        HStack(spacing: 4) {
            Text(title + ":")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            Text(value)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(highlight ? .mint : .white)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
    
    // MARK: - Plan Operations & Price Synchronization
    
    private func addPlan(_ newPlan: InsurancePlan) {
        var mutablePlan = newPlan
        // If this is the only plan or marked active, deactivate others
        if plans.isEmpty || mutablePlan.isActive {
            for i in 0..<plans.count {
                plans[i].isActive = false
            }
            mutablePlan.isActive = true
        }
        
        plans.append(mutablePlan)
        InsurancePlanStore.savePlans(plans)
        
        if mutablePlan.isActive {
            applyPlanPricing(mutablePlan)
        }
    }
    
    private func updatePlan(_ updatedPlan: InsurancePlan) {
        if let index = plans.firstIndex(where: { $0.id == updatedPlan.id }) {
            plans[index] = updatedPlan
            
            if updatedPlan.isActive {
                // Ensure other plans are not active
                for i in 0..<plans.count where plans[i].id != updatedPlan.id {
                    plans[i].isActive = false
                }
                applyPlanPricing(updatedPlan)
            }
            
            InsurancePlanStore.savePlans(plans)
        }
    }
    
    private func activatePlan(_ plan: InsurancePlan) {
        for i in 0..<plans.count {
            plans[i].isActive = (plans[i].id == plan.id)
        }
        InsurancePlanStore.savePlans(plans)
        applyPlanPricing(plan)
    }
    
    private func deletePlan(_ plan: InsurancePlan) {
        let wasActive = plan.isActive
        plans.removeAll { $0.id == plan.id }
        
        // If we deleted the active plan and there are other plans, activate the first one
        if wasActive, let first = plans.first {
            plans[0].isActive = true
            applyPlanPricing(first)
        }
        
        InsurancePlanStore.savePlans(plans)
    }
    
    /// Updates all logged medication prices to what they would be under this insurance plan.
    /// Crucial: ACA Preventive medications and any $0 copay drugs are preserved at $0!
    private func applyPlanPricing(_ plan: InsurancePlan) {
        Task {
            let (updatedMeds, updatedCount, preservedCount) = await HealthcareGovService.shared.syncMedicationsWithPlan(
                medications: medications,
                plan: plan
            )
            
            await MainActor.run {
                self.medications = updatedMeds
                MedicationStore.save(updatedMeds, key: "medications")
                
                let priceDescription = plan.isUninsured ? "cash prices" : "\(plan.insuranceName) copay rates"
                self.syncAlertMessage = "Updated \(updatedCount) medication(s) to \(priceDescription). \(preservedCount) $0 medication(s) were preserved at $0."
                self.showingSyncAlert = true
            }
        }
    }
}
