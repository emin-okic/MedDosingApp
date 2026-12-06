import SwiftUI

/// View to create and add a new insurance plan using the Healthcare.gov API.
/// Collects minimal information: insurance name search with quick carrier chips
/// and optional ZIP code (prefilled with default or saved value).
struct AddInsurancePlanView: View {
    @Environment(\.dismiss) private var dismiss
    
    let onPlanAdded: (InsurancePlan) -> Void
    
    @State private var insuranceQuery: String = ""
    @State private var zipCode: String = InsurancePlanStore.getLastZipCode()
    @State private var isSearching: Bool = false
    @State private var searchError: String?
    @State private var searchResults: [InsurancePlan] = []
    @State private var isShowingEstimateProfile = false
    @State private var selectedPlan: InsurancePlan?
    @State private var makeActive: Bool = true
    
    // Quick carrier selection chips for common issuers
    private let commonCarriers = [
        "Blue Cross",
        "UnitedHealthcare",
        "Oscar",
        "Kaiser"
    ]
    
    private var hasUninsuredPlan: Bool {
        InsurancePlanStore.loadPlans().contains(where: \.isUninsured)
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerSection
                        minimalInputSection
                        
                        if isSearching {
                            loadingSection
                        } else if let error = searchError {
                            errorSection(error)
                        } else if !searchResults.isEmpty {
                            resultsSection
                        } else if !insuranceQuery.isEmpty {
                            emptyResultsSection
                        }
                        
                        if !hasUninsuredPlan {
                            uninsuredOption
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Add Insurance Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundStyle(.mint)
                }
            }
        }
    }
    
    // MARK: - Subviews
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "shield.checkered")
                    .font(.system(size: 20))
                    .foregroundStyle(.mint)
                Text("Search HealthCare.gov")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.mint)
                    .textCase(.uppercase)
                    .tracking(1)
            }
            
            Text("Find Your Coverage")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
            
            Text("Enter your insurance provider name. We'll automatically look up standard copay tiers from HealthCare.gov to update your medication prices.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .lineSpacing(2)
        }
        .padding(18)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.1), lineWidth: 1)
        )
    }
    
    private var minimalInputSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Primary Search Field: Insurance Name
            VStack(alignment: .leading, spacing: 6) {
                Text("Insurance Provider Name")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
                
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.mint)
                        .font(.system(size: 16))
                    
                    TextField("e.g., Blue Cross, Aetna, Cigna...", text: $insuranceQuery)
                        .foregroundStyle(.white)
                        .autocorrectionDisabled()
                        .onSubmit {
                            performSearch()
                        }
                    
                    if !insuranceQuery.isEmpty {
                        Button {
                            insuranceQuery = ""
                            searchResults = []
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.white.opacity(0.4))
                        }
                    }
                }
                .padding(14)
                .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.12), lineWidth: 1)
                )
            }
            
            // Quick Carrier Chips
            VStack(alignment: .leading, spacing: 8) {
                Text("Quick Select Carrier:")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.5))
                
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(commonCarriers, id: \.self) { carrier in
                            Button {
                                insuranceQuery = carrier
                                performSearch()
                            } label: {
                                Text(carrier)
                                    .font(.caption.weight(.medium))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        insuranceQuery.lowercased() == carrier.lowercased()
                                            ? Color.mint.opacity(0.25)
                                            : Color.white.opacity(0.08),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(
                                        insuranceQuery.lowercased() == carrier.lowercased()
                                            ? Color.mint
                                            : Color.white.opacity(0.8)
                                    )
                                    .overlay(
                                        Capsule()
                                            .stroke(
                                                insuranceQuery.lowercased() == carrier.lowercased()
                                                    ? Color.mint.opacity(0.6)
                                                    : Color.white.opacity(0.1),
                                                lineWidth: 1
                                            )
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Minimal Location Row (ZIP code, prefilled with sensible default)
            HStack(spacing: 12) {
                Image(systemName: "mappin.circle.fill")
                    .foregroundStyle(.mint.opacity(0.8))
                
                Text("Location:")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.6))
                
                TextField("ZIP Code", text: $zipCode)
                    .keyboardType(.numberPad)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 65)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                
                Spacer()
                
                Button {
                    performSearch()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11))
                        Text("Search Plans")
                            .font(.caption.weight(.bold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.mint, in: Capsule())
                    .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
    
    private var uninsuredOption: some View {
        Button {
            saveAndDismiss(plan: .uninsured)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "banknote.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.mint)

                VStack(alignment: .leading, spacing: 3) {
                    Text("I’m Uninsured")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Use cash prices, including coupon discounts when available.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                        .multilineTextAlignment(.leading)
                }

                Spacer()
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(.mint)
            }
            .padding(14)
            .background(.mint.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(.mint.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var loadingSection: some View {
        HStack(spacing: 12) {
            ProgressView()
                .tint(.mint)
            Text("Connecting to HealthCare.gov...")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 30)
    }
    
    private func errorSection(_ error: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text("Unable to fetch plans")
                .font(.headline)
                .foregroundStyle(.white)
            Text(error)
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.6))
            
            Button("Try Again") {
                performSearch()
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(.mint)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
    
    private var emptyResultsSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.largeTitle)
                .foregroundStyle(.white.opacity(0.3))
            Text("No matching plans found")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.8))
            Text("Try searching with another carrier name (e.g., Blue Cross, Aetna, Cigna) or check your ZIP code.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.5))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
    
    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(isShowingEstimateProfile ? "\(searchResults.first?.insuranceName ?? "Insurance") Estimate Profile" : "Available Plans (\(searchResults.count))")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                
                Spacer()
                
                Text(isShowingEstimateProfile ? "Tap to add, then edit" : "Tap a plan to add")
                    .font(.caption2)
                    .foregroundStyle(.mint)
            }

            if isShowingEstimateProfile {
                Text("Marketplace results were unavailable or used a different issuer name. This local profile works without the API; edit its copays to match your benefit summary.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(12)
                    .background(.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            
            ForEach(searchResults) { plan in
                planCard(plan)
            }
        }
    }
    
    private func planCard(_ plan: InsurancePlan) -> some View {
        Button {
            saveAndDismiss(plan: plan)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(plan.insuranceName)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.mint)
                            .lineLimit(1)
                        
                        Text(plan.planName)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }
                    
                    Spacer()
                    
                    // Metal badge
                    Text(plan.metalLevel)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(metalColor(plan.metalLevel).opacity(0.2), in: Capsule())
                        .foregroundStyle(metalColor(plan.metalLevel))
                }
                
                // Copay Highlights
                HStack(spacing: 8) {
                    copayPill(title: "Generic Copay", amount: plan.formattedGenericCopay, isHighlight: true)
                    copayPill(title: "Brand Copay", amount: plan.formattedBrandCopay, isHighlight: false)
                    
                    Spacer()
                    
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.mint)
                }
            }
            .padding(16)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.white.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
    
    private func copayPill(title: String, amount: String, isHighlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            Text(amount)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(isHighlight ? .mint : .white)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
    
    private func metalColor(_ level: String) -> Color {
        switch level.lowercased() {
        case "bronze": return Color(red: 0.8, green: 0.5, blue: 0.2)
        case "silver": return Color(red: 0.75, green: 0.75, blue: 0.8)
        case "gold": return Color(red: 0.95, green: 0.8, blue: 0.2)
        case "platinum": return Color(red: 0.6, green: 0.8, blue: 0.9)
        default: return .mint
        }
    }
    
    // MARK: - Actions
    
    private func performSearch() {
        guard !isSearching else { return }
        isSearching = true
        searchError = nil
        isShowingEstimateProfile = false
        
        let query = insuranceQuery
        let zip = zipCode.isEmpty ? "75001" : zipCode
        InsurancePlanStore.saveLastZipCode(zip)
        
        Task {
            do {
                let plans = try await HealthcareGovService.shared.searchPlans(
                    insuranceName: query,
                    zipcode: zip
                )
                await MainActor.run {
                    let fallbackPlan = plans.isEmpty ? estimateProfile(for: query, zipCode: zip) : nil
                    self.searchResults = fallbackPlan.map { [$0] } ?? plans
                    self.isShowingEstimateProfile = fallbackPlan != nil
                    self.isSearching = false
                    if plans.isEmpty && !query.isEmpty && fallbackPlan == nil {
                        self.searchError = "No plans found matching \"\(query)\" in ZIP \(zip). Try another carrier name or ZIP."
                    }
                }
            } catch {
                await MainActor.run {
                    self.searchError = "Network error: \(error.localizedDescription)"
                    self.isSearching = false
                }
            }
        }
    }

    private func isBlueCrossQuery(_ query: String) -> Bool {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized.contains("blue cross") ||
            normalized.contains("blue shield") ||
            normalized.contains("wellmark")
    }

    private func estimateProfile(for query: String, zipCode: String) -> InsurancePlan? {
        if isBlueCrossQuery(query) {
            return BlueCrossPricingCatalog.wellmarkEstimateProfile(zipCode: zipCode)
        }

        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard normalized.contains("oscar") else { return nil }

        return InsurancePlan(
            insuranceName: "Oscar Health",
            planName: "Oscar estimate profile — edit to match your benefits",
            metalLevel: "Estimate",
            planType: "Commercial",
            genericCopay: 15.0,
            preferredBrandCopay: 55.0,
            nonPreferredBrandCopay: 100.0,
            specialtyCopay: 300.0,
            deductible: 0.0,
            zipCode: zipCode,
            state: "",
            isActive: false
        )
    }
    
    private func saveAndDismiss(plan: InsurancePlan) {
        var newPlan = plan
        newPlan.isActive = makeActive
        onPlanAdded(newPlan)
        dismiss()
    }
}
