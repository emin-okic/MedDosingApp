import SwiftUI

/// Local Blue Cross and Blue Shield estimate profiles for comparing drug tiers.
public struct BlueCrossPlanPreset: Identifiable, Sendable {
    public let id: String
    public let planName: String
    public let issuerName: String
    public let metalLevel: String
    public let planType: String
    public let planId: String
    public let genericCopay: Double
    public let preferredBrandCopay: Double
    public let nonPreferredBrandCopay: Double
    public let specialtyCopay: Double
    public let deductible: Double
    public let summaryDescription: String
    public let adhdPricingSummary: String
    
    public init(
        id: String,
        planName: String,
        issuerName: String = "Blue Cross and Blue Shield",
        metalLevel: String,
        planType: String,
        planId: String,
        genericCopay: Double,
        preferredBrandCopay: Double,
        nonPreferredBrandCopay: Double,
        specialtyCopay: Double,
        deductible: Double,
        summaryDescription: String,
        adhdPricingSummary: String
    ) {
        self.id = id
        self.planName = planName
        self.issuerName = issuerName
        self.metalLevel = metalLevel
        self.planType = planType
        self.planId = planId
        self.genericCopay = genericCopay
        self.preferredBrandCopay = preferredBrandCopay
        self.nonPreferredBrandCopay = nonPreferredBrandCopay
        self.specialtyCopay = specialtyCopay
        self.deductible = deductible
        self.summaryDescription = summaryDescription
        self.adhdPricingSummary = adhdPricingSummary
    }
    
    public func toInsurancePlan(zipCode: String = "75001", state: String = "TX") -> InsurancePlan {
        InsurancePlan(
            insuranceName: issuerName,
            planName: planName,
            planId: planId,
            issuerId: "33602",
            metalLevel: metalLevel,
            planType: planType,
            genericCopay: genericCopay,
            preferredBrandCopay: preferredBrandCopay,
            nonPreferredBrandCopay: nonPreferredBrandCopay,
            specialtyCopay: specialtyCopay,
            deductible: deductible,
            zipCode: zipCode,
            state: state,
            isActive: true
        )
    }
}

/// Tier-based estimate profiles for Blue Cross and Blue Shield plans.
/// Actual pharmacy prices, deductible progress, and formulary placement must be
/// confirmed through the member's plan or the Marketplace plan data.
public enum BlueCrossPricingCatalog {
    
    public static let presets: [BlueCrossPlanPreset] = [
        BlueCrossPlanPreset(
            id: "bcbs-gold-206",
            planName: "Blue Advantage Gold HMO℠ 206",
            issuerName: "Blue Cross and Blue Shield of Texas",
            metalLevel: "Gold",
            planType: "HMO",
            planId: "33602TX0460561",
            genericCopay: 10.0,
            preferredBrandCopay: 45.0,
            nonPreferredBrandCopay: 90.0,
            specialtyCopay: 250.0,
            deductible: 1500.0,
            summaryDescription: "Lowest copays for prescriptions and visits. Standard $10 generic copay before deductible.",
            adhdPricingSummary: "Generic Adderall: $10 • Generic Vyvanse: $10 • Brand Vyvanse: $45"
        ),
        BlueCrossPlanPreset(
            id: "bcbs-silver-205",
            planName: "Blue Advantage Silver HMO℠ 205",
            issuerName: "Blue Cross and Blue Shield of Texas",
            metalLevel: "Silver",
            planType: "HMO",
            planId: "33602TX0460686",
            genericCopay: 20.0,
            preferredBrandCopay: 60.0,
            nonPreferredBrandCopay: 120.0,
            specialtyCopay: 300.0,
            deductible: 5800.0,
            summaryDescription: "Balanced monthly premium with $20 generic copays and cost-sharing reduction eligibility.",
            adhdPricingSummary: "Generic Adderall: $20 • Generic Vyvanse: $20 • Brand Vyvanse: $60"
        ),
        BlueCrossPlanPreset(
            id: "bcbs-bronze-402",
            planName: "MyBlue Health Bronze℠ 402",
            issuerName: "Blue Cross and Blue Shield of Texas",
            metalLevel: "Bronze",
            planType: "HMO",
            planId: "33602TX0461117",
            genericCopay: 10.0,
            preferredBrandCopay: 75.0,
            nonPreferredBrandCopay: 150.0,
            specialtyCopay: 350.0,
            deductible: 7500.0,
            summaryDescription: "Popular bronze plan with discounted $10 generic copays before deductible.",
            adhdPricingSummary: "Generic Adderall: $10 • Generic Vyvanse: $10 • Brand Vyvanse: $75"
        ),
        BlueCrossPlanPreset(
            id: "bcbs-bronze-std",
            planName: "MyBlue Health Bronze℠ Standard",
            issuerName: "Blue Cross and Blue Shield of Texas",
            metalLevel: "Bronze",
            planType: "HMO",
            planId: "33602TX0461159",
            genericCopay: 25.0,
            preferredBrandCopay: 80.0,
            nonPreferredBrandCopay: 160.0,
            specialtyCopay: 350.0,
            deductible: 7500.0,
            summaryDescription: "CMS standardized bronze plan with set $25 generic drug copay structure.",
            adhdPricingSummary: "Generic Adderall: $25 • Generic Vyvanse: $25 • Brand Vyvanse: $80"
        ),
        BlueCrossPlanPreset(
            id: "bcbs-ppo-choice",
            planName: "Blue Choice PPO℠ Comprehensive",
            issuerName: "Blue Cross and Blue Shield",
            metalLevel: "Gold",
            planType: "PPO",
            planId: "33602-PPO-CHOICE",
            genericCopay: 10.0,
            preferredBrandCopay: 40.0,
            nonPreferredBrandCopay: 80.0,
            specialtyCopay: 200.0,
            deductible: 2000.0,
            summaryDescription: "Nationwide PPO network. Out-of-network coverage with low $10 preferred generic copays.",
            adhdPricingSummary: "Generic Adderall: $10 • Generic Vyvanse: $10 • Brand Vyvanse: $40"
        ),
        BlueCrossPlanPreset(
            id: "bcbs-fep-basic",
            planName: "BCBS Federal Employee (FEP) Basic Option",
            issuerName: "Blue Cross and Blue Shield Association",
            metalLevel: "Platinum",
            planType: "PPO",
            planId: "BCBS-FEP-BASIC",
            genericCopay: 5.0,
            preferredBrandCopay: 50.0,
            nonPreferredBrandCopay: 85.0,
            specialtyCopay: 85.0,
            deductible: 0.0,
            summaryDescription: "Zero deductible federal plan with $5 preferred retail generic copays.",
            adhdPricingSummary: "Generic Adderall: $5 • Generic Vyvanse: $5 • Brand Vyvanse: $50"
        ),
        BlueCrossPlanPreset(
            id: "bcbs-fep-std",
            planName: "BCBS Federal Employee (FEP) Standard Option",
            issuerName: "Blue Cross and Blue Shield Association",
            metalLevel: "Gold",
            planType: "PPO",
            planId: "BCBS-FEP-STD",
            genericCopay: 7.5,
            preferredBrandCopay: 45.0,
            nonPreferredBrandCopay: 90.0,
            specialtyCopay: 65.0,
            deductible: 350.0,
            summaryDescription: "Federal standard option with 30% brand coinsurance ($45 typical) and $7.50 generic copays.",
            adhdPricingSummary: "Generic Adderall: $7.50 • Generic Vyvanse: $7.50 • Brand Vyvanse: $45"
        ),
        BlueCrossPlanPreset(
            id: "bcbs-sec-hmo",
            planName: "Blue Advantage Security HMO℠ 200 (Catastrophic)",
            issuerName: "Blue Cross and Blue Shield of Texas",
            metalLevel: "Catastrophic",
            planType: "HMO",
            planId: "33602TX0460661",
            genericCopay: 0.0,
            preferredBrandCopay: 80.0,
            nonPreferredBrandCopay: 160.0,
            specialtyCopay: 350.0,
            deductible: 9200.0,
            summaryDescription: "Young adult/hardship catastrophic plan. Full $0 copay for ACA preventive care.",
            adhdPricingSummary: "ACA Drugs: $0 • Generic Adderall: $35 post-deductible"
        )
    ]
    
    /// Converts all presets to InsurancePlan models.
    public static func allInsurancePlans(zipCode: String = "75001", state: String = "TX") -> [InsurancePlan] {
        presets.map { $0.toInsurancePlan(zipCode: zipCode, state: state) }
    }

    /// A usable offline starting point when a Marketplace search is unavailable.
    /// The member can edit these tier estimates to match their benefit summary.
    public static func wellmarkEstimateProfile(zipCode: String) -> InsurancePlan {
        InsurancePlan(
            insuranceName: "Wellmark Blue Cross and Blue Shield",
            planName: "Blue Cross estimate profile — edit to match your benefits",
            metalLevel: "Estimate",
            planType: "Commercial",
            genericCopay: 15.0,
            preferredBrandCopay: 55.0,
            nonPreferredBrandCopay: 100.0,
            specialtyCopay: 300.0,
            deductible: 0.0,
            zipCode: zipCode,
            state: "IA",
            isActive: false
        )
    }
}

/// Calculation Sheet modal view explaining Blue Cross drug tiers and allowing 1-tap activation.
public struct BlueCrossCalculationSheetView: View {
    @Environment(\.dismiss) private var dismiss
    
    let onSelectPlan: (InsurancePlan) -> Void
    
    @State private var selectedTab: Int = 0
    
    public init(onSelectPlan: @escaping (InsurancePlan) -> Void) {
        self.onSelectPlan = onSelectPlan
    }
    
    public var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerHero
                        calculationFormulaCard
                        adhdBenchmarkCard
                        plansListSection
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                }
            }
            .navigationTitle("Blue Cross Pricing Sheet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                    .foregroundStyle(.mint)
                }
            }
        }
    }
    
    // MARK: - Subviews
    
    private var headerHero: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "cross.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.blue)
                Text("Blue Cross and Blue Shield")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.blue)
                    .textCase(.uppercase)
                    .tracking(1)
            }
            
            Text("Formulary & Copay Calculation Sheet")
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
            
            Text("Tier-based estimates for common Blue Cross plans. Actual prices vary by plan year, pharmacy, deductible progress, and formulary; confirm in your member account.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
        }
        .padding(18)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.blue.opacity(0.3), lineWidth: 1)
        )
    }
    
    private var calculationFormulaCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How Blue Cross Calculates Medication Prices")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.mint)
            
            VStack(spacing: 8) {
                tierRow(
                    tier: "Tier 0: ACA Mandate",
                    copay: "$0.00 Copay",
                    desc: "Aspirin, Statins, Contraceptives, PrEP (100% covered under ACA §2713)",
                    badgeColor: .mint
                )
                
                tierRow(
                    tier: "Tier 1: Generic",
                    copay: "$5 – $25 Copay",
                    desc: "Generic Adderall, Lisdexamfetamine, Concerta, Ritalin, Metformin",
                    badgeColor: .blue
                )
                
                tierRow(
                    tier: "Tier 2: Preferred Brand",
                    copay: "$40 – $75 Copay",
                    desc: "Brand Vyvanse, Qelbree, Ozempic, Jardiance, Eliquis",
                    badgeColor: .orange
                )
                
                tierRow(
                    tier: "Tier 3: Non-Preferred",
                    copay: "$80 – $160 Copay",
                    desc: "Brand Adderall XR, Brand Focalin XR, Mydayis, higher-tier brands",
                    badgeColor: .purple
                )
                
                tierRow(
                    tier: "Tier 4: Specialty",
                    copay: "$250 – $350 or 25%",
                    desc: "Biologics, specialty injectables, and complex therapies",
                    badgeColor: .red
                )
            }
        }
        .padding(16)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.1), lineWidth: 1)
        )
    }
    
    private func tierRow(tier: String, copay: String, desc: String, badgeColor: Color) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tier)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                Text(desc)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.6))
            }
            
            Spacer()
            
            Text(copay)
                .font(.caption.weight(.bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(badgeColor.opacity(0.2), in: Capsule())
                .foregroundStyle(badgeColor)
        }
        .padding(10)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
    
    private var adhdBenchmarkCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("ADHD Medication Price Estimates", systemImage: "bolt.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.mint)
                Spacer()
                Text("Tier estimates")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.5))
            }
            
            VStack(spacing: 6) {
                adhdRow(drug: "Generic Adderall 20mg", retail: "$75.00", bcbsCopay: "$10.00", save: "Save $65")
                adhdRow(drug: "Generic Vyvanse (Lisdexamfetamine)", retail: "$95.00", bcbsCopay: "$10.00", save: "Save $85")
                adhdRow(drug: "Brand Vyvanse 50mg", retail: "$380.00", bcbsCopay: "$45.00", save: "Save $335")
                adhdRow(drug: "Generic Concerta 36mg", retail: "$90.00", bcbsCopay: "$10.00", save: "Save $80")
                adhdRow(drug: "Strattera (Atomoxetine)", retail: "$65.00", bcbsCopay: "$10.00", save: "Save $55")
            }
        }
        .padding(16)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.white.opacity(0.1), lineWidth: 1)
        )
    }
    
    private func adhdRow(drug: String, retail: String, bcbsCopay: String, save: String) -> some View {
        HStack {
            Text(drug)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
            
            Spacer()
            
            Text("Retail: \(retail)")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.4))
                .strikethrough()
            
            Text(bcbsCopay)
                .font(.caption.weight(.bold))
                .foregroundStyle(.mint)
            
            Text(save)
                .font(.system(size: 9, weight: .bold))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.mint.opacity(0.2), in: Capsule())
                .foregroundStyle(.mint)
        }
        .padding(.vertical, 4)
    }
    
    private var plansListSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Select Blue Cross Plan (\(BlueCrossPricingCatalog.presets.count))")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
            
            ForEach(BlueCrossPricingCatalog.presets) { preset in
                presetCard(preset)
            }
        }
    }
    
    private func presetCard(_ preset: BlueCrossPlanPreset) -> some View {
        Button {
            let plan = preset.toInsurancePlan()
            onSelectPlan(plan)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(preset.issuerName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.blue)
                        
                        Text(preset.planName)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                    }
                    
                    Spacer()
                    
                    Text(preset.metalLevel)
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.blue.opacity(0.2), in: Capsule())
                        .foregroundStyle(.blue)
                }
                
                Text(preset.summaryDescription)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                
                HStack(spacing: 8) {
                    copayBadge(label: "Generic", amount: "$\(Int(preset.genericCopay))", isMint: true)
                    copayBadge(label: "Brand", amount: "$\(Int(preset.preferredBrandCopay))", isMint: false)
                    copayBadge(label: "Deductible", amount: preset.deductible == 0 ? "$0" : "$\(Int(preset.deductible))", isMint: false)
                    
                    Spacer()
                    
                    HStack(spacing: 4) {
                        Text("Apply")
                            .font(.caption.weight(.bold))
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .foregroundStyle(.mint)
                }
                
                HStack(spacing: 4) {
                    Image(systemName: "pills.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(.white.opacity(0.4))
                    Text(preset.adhdPricingSummary)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.5))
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
    
    private func copayBadge(label: String, amount: String, isMint: Bool) -> some View {
        HStack(spacing: 3) {
            Text(label + ":")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.5))
            Text(amount)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(isMint ? .mint : .white)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}
