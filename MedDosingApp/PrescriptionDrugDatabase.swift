import Foundation

/// Medication coverage and cost-sharing tiers.
public enum DrugTier: String, Codable, CaseIterable, Sendable {
    case acaPreventive = "ACA $0 Preventive"
    case generic = "Tier 1: Generic"
    case preferredBrand = "Tier 2: Preferred Brand"
    case nonPreferredBrand = "Tier 3: Non-Preferred Brand"
    case specialty = "Tier 4: Specialty"
    
    public var shortName: String {
        switch self {
        case .acaPreventive: return "ACA $0"
        case .generic: return "Generic"
        case .preferredBrand: return "Brand (Preferred)"
        case .nonPreferredBrand: return "Brand (Non-Pref)"
        case .specialty: return "Specialty"
        }
    }
}

/// Represents a prescription medication with clinical categorization,
/// formulary tier classification, typical retail cash cost, and copay estimation.
public struct PrescriptionDrug: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let genericName: String
    public let brandName: String?
    public let category: String          // e.g. "ADHD", "Cardiovascular", "Mental Health", "Diabetes"
    public let subcategory: String       // e.g. "Stimulant", "Non-Stimulant", "SSRI", "Statin"
    public let tier: DrugTier
    public let typicalRetailPrice: Double // Typical cash price without insurance
    public let isACAPreventive: Bool
    public let rxcui: String?
    public let details: String
    
    public init(
        id: String = UUID().uuidString,
        name: String,
        genericName: String,
        brandName: String? = nil,
        category: String,
        subcategory: String,
        tier: DrugTier,
        typicalRetailPrice: Double,
        isACAPreventive: Bool = false,
        rxcui: String? = nil,
        details: String = ""
    ) {
        self.id = id
        self.name = name
        self.genericName = genericName
        self.brandName = brandName
        self.category = category
        self.subcategory = subcategory
        self.tier = tier
        self.typicalRetailPrice = typicalRetailPrice
        self.isACAPreventive = isACAPreventive
        self.rxcui = rxcui
        self.details = details
    }
    
    /// Calculates the real copay and price estimate based on the active insurance plan.
    public func estimatePrice(plan: InsurancePlan?) -> (copay: Double, retail: Double, tierLabel: String, planApplied: String?) {
        // Uninsured users see the catalog cash price rather than an insurance copay.
        if plan?.isUninsured == true {
            return (typicalRetailPrice, typicalRetailPrice, "Cash Price", plan?.insuranceName)
        }

        // If ACA $0 Preventive, federal law mandates $0 copay
        if isACAPreventive {
            return (0.0, typicalRetailPrice, "ACA $0 Copay (Federal Mandate)", plan?.insuranceName)
        }
        
        guard let plan = plan else {
            // Benchmark estimation if no insurance plan is active yet
            let defaultCopay: Double
            switch tier {
            case .acaPreventive: defaultCopay = 0.0
            case .generic: defaultCopay = 10.0
            case .preferredBrand: defaultCopay = 45.0
            case .nonPreferredBrand: defaultCopay = 90.0
            case .specialty: defaultCopay = 250.0
            }
            return (defaultCopay, typicalRetailPrice, tier.shortName, nil)
        }
        
        let estimatedCopay: Double
        switch tier {
        case .acaPreventive:
            estimatedCopay = 0.0
        case .generic:
            estimatedCopay = plan.genericCopay
        case .preferredBrand:
            estimatedCopay = plan.preferredBrandCopay
        case .nonPreferredBrand:
            estimatedCopay = plan.nonPreferredBrandCopay
        case .specialty:
            estimatedCopay = plan.specialtyCopay
        }
        
        return (estimatedCopay, typicalRetailPrice, tier.shortName, plan.insuranceName)
    }
    
    public func matches(query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return false }
        if name.localizedCaseInsensitiveContains(trimmed) { return true }
        if genericName.localizedCaseInsensitiveContains(trimmed) { return true }
        if let brandName, brandName.localizedCaseInsensitiveContains(trimmed) { return true }
        if category.localizedCaseInsensitiveContains(trimmed) { return true }
        if subcategory.localizedCaseInsensitiveContains(trimmed) { return true }
        return false
    }
}

/// Comprehensive catalog of prescription medications including non-$0 ADHD drugs,
/// general maintenance drugs, and ACA $0 preventive drugs.
public enum PrescriptionDrugDatabase {
    
    // MARK: - ADHD Medications Catalog (Stimulant & Non-Stimulant)
    public static let adhdDrugs: [PrescriptionDrug] = [
        PrescriptionDrug(
            id: "adhd-adderall-gen",
            name: "Adderall (Amphetamine/Dextroamphetamine 20mg)",
            genericName: "Amphetamine / Dextroamphetamine",
            brandName: "Adderall",
            category: "ADHD",
            subcategory: "Stimulant (Generic)",
            tier: .generic,
            typicalRetailPrice: 65.0,
            isACAPreventive: false,
            rxcui: "1009147",
            details: "First-line central nervous system stimulant for ADHD. Most plans cover as Tier 1 generic copay."
        ),
        PrescriptionDrug(
            id: "adhd-adderall-xr",
            name: "Adderall XR 20mg (Extended Release)",
            genericName: "Amphetamine / Dextroamphetamine Extended-Release",
            brandName: "Adderall XR",
            category: "ADHD",
            subcategory: "Stimulant ER (Generic)",
            tier: .generic,
            typicalRetailPrice: 85.0,
            isACAPreventive: false,
            rxcui: "1009145",
            details: "12-hour dual-bead extended-release formulation. Widely covered at generic tier."
        ),
        PrescriptionDrug(
            id: "adhd-vyvanse-brand",
            name: "Vyvanse 30mg / 50mg (Lisdexamfetamine)",
            genericName: "Lisdexamfetamine Dimesylate",
            brandName: "Vyvanse",
            category: "ADHD",
            subcategory: "Stimulant (Brand)",
            tier: .preferredBrand,
            typicalRetailPrice: 380.0,
            isACAPreventive: false,
            rxcui: "1593858",
            details: "Brand-name prodrug formulation. Subject to Preferred Brand copay ($45-$75) on commercial plans."
        ),
        PrescriptionDrug(
            id: "adhd-lisdexamfetamine",
            name: "Lisdexamfetamine 30mg (Generic Vyvanse)",
            genericName: "Lisdexamfetamine Dimesylate",
            brandName: "Vyvanse",
            category: "ADHD",
            subcategory: "Stimulant (Generic)",
            tier: .generic,
            typicalRetailPrice: 95.0,
            isACAPreventive: false,
            rxcui: "1593856",
            details: "Generic Vyvanse approved by FDA. Substantially lower copay on Tier 1 / Tier 2."
        ),
        PrescriptionDrug(
            id: "adhd-concerta-gen",
            name: "Concerta 36mg (Methylphenidate ER)",
            genericName: "Methylphenidate Hydrochloride ER (OROS)",
            brandName: "Concerta",
            category: "ADHD",
            subcategory: "Stimulant ER (Generic)",
            tier: .generic,
            typicalRetailPrice: 90.0,
            isACAPreventive: false,
            rxcui: "1091157",
            details: "OROS osmotic delivery system. Generic version covered under standard generic copay."
        ),
        PrescriptionDrug(
            id: "adhd-ritalin-gen",
            name: "Ritalin 10mg / 20mg (Methylphenidate HCl)",
            genericName: "Methylphenidate Hydrochloride",
            brandName: "Ritalin",
            category: "ADHD",
            subcategory: "Stimulant (Generic)",
            tier: .generic,
            typicalRetailPrice: 45.0,
            isACAPreventive: false,
            rxcui: "1091143",
            details: "Short-acting stimulant for ADHD and narcolepsy. Generic Tier 1 standard copay."
        ),
        PrescriptionDrug(
            id: "adhd-focalin-xr",
            name: "Focalin XR 20mg (Dexmethylphenidate)",
            genericName: "Dexmethylphenidate Hydrochloride ER",
            brandName: "Focalin XR",
            category: "ADHD",
            subcategory: "Stimulant (Generic)",
            tier: .generic,
            typicalRetailPrice: 80.0,
            isACAPreventive: false,
            rxcui: "1006610",
            details: "Purified d-enantiomer of methylphenidate with lower dosing requirements."
        ),
        PrescriptionDrug(
            id: "adhd-strattera-gen",
            name: "Strattera 40mg (Atomoxetine)",
            genericName: "Atomoxetine Hydrochloride",
            brandName: "Strattera",
            category: "ADHD",
            subcategory: "Non-Stimulant (Generic)",
            tier: .generic,
            typicalRetailPrice: 65.0,
            isACAPreventive: false,
            rxcui: "352317",
            details: "Selective norepinephrine reuptake inhibitor (SNRI). Non-controlled non-stimulant."
        ),
        PrescriptionDrug(
            id: "adhd-intuniv-gen",
            name: "Intuniv 2mg (Guanfacine ER)",
            genericName: "Guanfacine Hydrochloride ER",
            brandName: "Intuniv",
            category: "ADHD",
            subcategory: "Non-Stimulant (Generic)",
            tier: .generic,
            typicalRetailPrice: 50.0,
            isACAPreventive: false,
            rxcui: "897718",
            details: "Alpha-2A adrenergic receptor agonist. Non-stimulant generic Tier 1."
        ),
        PrescriptionDrug(
            id: "adhd-kapvay-gen",
            name: "Kapvay 0.1mg (Clonidine ER)",
            genericName: "Clonidine Hydrochloride ER",
            brandName: "Kapvay",
            category: "ADHD",
            subcategory: "Non-Stimulant (Generic)",
            tier: .generic,
            typicalRetailPrice: 60.0,
            isACAPreventive: false,
            rxcui: "1009139",
            details: "Centrally acting alpha-2 agonist ER for ADHD adjunctive therapy."
        ),
        PrescriptionDrug(
            id: "adhd-qelbree-brand",
            name: "Qelbree 200mg (Viloxazine ER)",
            genericName: "Viloxazine Extended-Release",
            brandName: "Qelbree",
            category: "ADHD",
            subcategory: "Non-Stimulant (Brand)",
            tier: .preferredBrand,
            typicalRetailPrice: 340.0,
            isACAPreventive: false,
            rxcui: "2536848",
            details: "Novel non-stimulant selective norepinephrine reuptake inhibitor. Preferred Brand copay."
        ),
        PrescriptionDrug(
            id: "adhd-dexedrine-gen",
            name: "Dexedrine 10mg (Dextroamphetamine)",
            genericName: "Dextroamphetamine Sulfate",
            brandName: "Dexedrine",
            category: "ADHD",
            subcategory: "Stimulant (Generic)",
            tier: .generic,
            typicalRetailPrice: 55.0,
            isACAPreventive: false,
            rxcui: "1009140",
            details: "Pure dextroamphetamine formulation. Tier 1 generic copay on most plans."
        ),
        PrescriptionDrug(
            id: "adhd-mydayis-brand",
            name: "Mydayis 37.5mg (Amphetamine Salts 16hr)",
            genericName: "Mixed Amphetamine Salts Triple-Bead ER",
            brandName: "Mydayis",
            category: "ADHD",
            subcategory: "Stimulant (Brand)",
            tier: .preferredBrand,
            typicalRetailPrice: 360.0,
            isACAPreventive: false,
            rxcui: "1923058",
            details: "Up to 16 hours duration triple-bead formulation. Brand Tier 2 copay."
        ),
        PrescriptionDrug(
            id: "adhd-azstarys-brand",
            name: "Azstarys 39.2mg/7.8mg",
            genericName: "Serdexmethylphenidate / Dexmethylphenidate",
            brandName: "Azstarys",
            category: "ADHD",
            subcategory: "Stimulant (Brand)",
            tier: .preferredBrand,
            typicalRetailPrice: 375.0,
            isACAPreventive: false,
            rxcui: "2536850",
            details: "Dual-acting prodrug stimulant formulation. Tier 2 Preferred Brand."
        )
    ]
    
    // MARK: - Common Non-$0 Maintenance Medications
    public static let commonRxDrugs: [PrescriptionDrug] = [
        PrescriptionDrug(
            id: "rx-metformin",
            name: "Metformin 500mg / 1000mg",
            genericName: "Metformin Hydrochloride",
            brandName: "Glucophage",
            category: "Diabetes",
            subcategory: "Biguanide (Generic)",
            tier: .generic,
            typicalRetailPrice: 25.0,
            isACAPreventive: false,
            rxcui: "1043563",
            details: "First-line generic diabetes medication. Tier 1 generic copay ($10 or less)."
        ),
        PrescriptionDrug(
            id: "rx-lisinopril",
            name: "Lisinopril 10mg / 20mg",
            genericName: "Lisinopril",
            brandName: "Zestril",
            category: "Cardiovascular",
            subcategory: "ACE Inhibitor (Generic)",
            tier: .generic,
            typicalRetailPrice: 30.0,
            isACAPreventive: false,
            rxcui: "314076",
            details: "Blood pressure and heart failure medication. Tier 1 generic copay."
        ),
        PrescriptionDrug(
            id: "rx-omeprazole",
            name: "Omeprazole 20mg / 40mg",
            genericName: "Omeprazole",
            brandName: "Prilosec",
            category: "Gastrointestinal",
            subcategory: "Proton Pump Inhibitor (Generic)",
            tier: .generic,
            typicalRetailPrice: 35.0,
            isACAPreventive: false,
            rxcui: "312130",
            details: "Acid reflux and GERD therapy. Tier 1 generic copay."
        ),
        PrescriptionDrug(
            id: "rx-sertraline",
            name: "Sertraline 50mg / 100mg",
            genericName: "Sertraline Hydrochloride",
            brandName: "Zoloft",
            category: "Mental Health",
            subcategory: "SSRI (Generic)",
            tier: .generic,
            typicalRetailPrice: 40.0,
            isACAPreventive: false,
            rxcui: "312940",
            details: "First-line antidepressant and anti-anxiety. Tier 1 generic copay."
        ),
        PrescriptionDrug(
            id: "rx-escitalopram",
            name: "Escitalopram 10mg / 20mg",
            genericName: "Escitalopram Oxalate",
            brandName: "Lexapro",
            category: "Mental Health",
            subcategory: "SSRI (Generic)",
            tier: .generic,
            typicalRetailPrice: 45.0,
            isACAPreventive: false,
            rxcui: "352741",
            details: "Common SSRI for depression and generalized anxiety. Tier 1 generic."
        ),
        PrescriptionDrug(
            id: "rx-albuterol",
            name: "Albuterol HFA 90mcg Inhaler",
            genericName: "Albuterol Sulfate Inhalation Aerosol",
            brandName: "ProAir",
            category: "Respiratory",
            subcategory: "Beta-2 Agonist",
            tier: .generic,
            typicalRetailPrice: 65.0,
            isACAPreventive: false,
            rxcui: "746827",
            details: "Quick-relief bronchodilator for asthma and COPD. Standard generic copay."
        ),
        PrescriptionDrug(
            id: "rx-ozempic",
            name: "Ozempic 2mg / 4mg (Semaglutide)",
            genericName: "Semaglutide Injection",
            brandName: "Ozempic",
            category: "Diabetes",
            subcategory: "GLP-1 RA (Brand)",
            tier: .preferredBrand,
            typicalRetailPrice: 950.0,
            isACAPreventive: false,
            rxcui: "2398842",
            details: "Weekly GLP-1 receptor agonist. Covered as Preferred Brand ($45-$90 copay) on commercial plans."
        ),
        PrescriptionDrug(
            id: "rx-eliquis",
            name: "Eliquis 5mg (Apixaban)",
            genericName: "Apixaban",
            brandName: "Eliquis",
            category: "Cardiovascular",
            subcategory: "NOAC Blood Thinner (Brand)",
            tier: .preferredBrand,
            typicalRetailPrice: 560.0,
            isACAPreventive: false,
            rxcui: "1364430",
            details: "Anticoagulant for stroke and DVT prevention. Preferred Brand copay."
        ),
        PrescriptionDrug(
            id: "rx-jardiance",
            name: "Jardiance 10mg / 25mg",
            genericName: "Empagliflozin",
            brandName: "Jardiance",
            category: "Diabetes",
            subcategory: "SGLT2 Inhibitor (Brand)",
            tier: .preferredBrand,
            typicalRetailPrice: 590.0,
            isACAPreventive: false,
            rxcui: "1545653",
            details: "SGLT2 inhibitor for glycemic control and cardio protection. Tier 2 Preferred Brand."
        )
    ]
    
    // MARK: - Combined Database with ACA $0 Drugs Bridge
    public static var allDrugs: [PrescriptionDrug] {
        var list = adhdDrugs + commonRxDrugs
        
        // Add ACA preventive drugs converted to PrescriptionDrug format
        for aca in ACAPreventiveDatabase.medications {
            list.append(
                PrescriptionDrug(
                    id: "aca-\(aca.id)",
                    name: aca.name,
                    genericName: aca.genericName,
                    brandName: aca.brandName,
                    category: "Preventive Care",
                    subcategory: aca.category,
                    tier: .acaPreventive,
                    typicalRetailPrice: 20.0,
                    isACAPreventive: true,
                    rxcui: nil,
                    details: aca.details
                )
            )
        }
        
        return list
    }
    
    // MARK: - Queries & Suggestions
    
    /// Returns suggestions matching the query across all drug categories or filtered by category.
    public static func suggestions(
        for query: String,
        categoryFilter: String? = nil,
        limit: Int = 3
    ) -> [PrescriptionDrug] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if trimmed.isEmpty {
            return []
        }
        
        var matches = allDrugs.filter { drug in
            if let filter = categoryFilter {
                if filter == "ADHD" && drug.category != "ADHD" { return false }
                if filter == "Common Rx" && (drug.category == "ADHD" || drug.isACAPreventive) { return false }
                if filter == "ACA $0" && !drug.isACAPreventive { return false }
            }
            return drug.matches(query: trimmed)
        }
        
        // Prefer the closest medication-name match before broader category matches.
        matches.sort { a, b in
            let aRank = matchRank(for: a, query: trimmed)
            let bRank = matchRank(for: b, query: trimmed)
            if aRank != bRank { return aRank < bRank }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        
        return Array(matches.prefix(limit))
    }

    private static func matchRank(for drug: PrescriptionDrug, query: String) -> Int {
        let names = [drug.name, drug.genericName, drug.brandName ?? ""]
        if names.contains(where: { $0.lowercased() == query.lowercased() }) { return 0 }
        if names.contains(where: { $0.lowercased().hasPrefix(query.lowercased()) }) { return 1 }
        if names.contains(where: { $0.localizedCaseInsensitiveContains(query) }) { return 2 }
        return 3
    }
    
    /// Finds a drug match by name or generic name.
    public static func findMatch(for query: String) -> PrescriptionDrug? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return nil }
        if let exactMatch = allDrugs.first(where: {
            $0.name.lowercased() == trimmed ||
            $0.genericName.lowercased() == trimmed ||
            ($0.brandName?.lowercased() == trimmed)
        }) {
            return exactMatch
        }

        return allDrugs.first(where: { $0.matches(query: trimmed) })
    }
    
    /// Estimates price for any given medication name and active insurance plan.
    public static func estimatePrice(drugName: String, plan: InsurancePlan?) -> (copay: Double, retail: Double, tierLabel: String, isACAPreventive: Bool) {
        // 1. Check ACA database first
        if ACAPreventiveDatabase.isACAPreventive(name: drugName) {
            return (0.0, 25.0, "ACA $0 Copay (Federal Mandate)", true)
        }
        
        // 2. Check PrescriptionDrugDatabase match
        if let match = findMatch(for: drugName) {
            let res = match.estimatePrice(plan: plan)
            return (res.copay, res.retail, res.tierLabel, match.isACAPreventive)
        }
        
        // 3. Fallback: Generic tier copay from active plan
        if let plan = plan {
            return (plan.genericCopay, 50.0, "Generic (Tier 1)", false)
        } else {
            return (10.0, 50.0, "Generic (Benchmark)", false)
        }
    }
}
