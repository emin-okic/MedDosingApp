import Foundation

/// Represents a health insurance plan configured by the user or fetched via Healthcare.gov.
public struct InsurancePlan: Identifiable, Codable, Equatable, Hashable {
    public var id: UUID
    public var insuranceName: String           // e.g. "Blue Cross and Blue Shield of Texas"
    public var planName: String                // e.g. "MyBlue Health Bronze 402"
    public var planId: String                  // CMS HIOS Plan ID, e.g. "47501TX0040006"
    public var issuerId: String                // CMS Issuer ID, e.g. "34826"
    public var metalLevel: String              // "Bronze", "Silver", "Gold", "Platinum", "Catastrophic"
    public var planType: String                // "HMO", "PPO", "EPO", "POS"
    public var genericCopay: Double            // Copay amount for generic drugs, e.g. 10.0
    public var preferredBrandCopay: Double     // Copay amount for preferred brand drugs, e.g. 45.0
    public var nonPreferredBrandCopay: Double  // Copay amount for non-preferred brand drugs, e.g. 90.0
    public var specialtyCopay: Double          // Copay amount for specialty drugs, e.g. 250.0
    public var deductible: Double              // Individual deductible, e.g. 7500.0
    public var zipCode: String                 // Zipcode used to locate plan, e.g. "75001"
    public var state: String                   // State abbreviation, e.g. "TX"
    public var isActive: Bool                  // True if this plan's copays are applied to medications
    public var dateAdded: Date

    /// True for the built-in cash-price option rather than an insurance plan.
    public var isUninsured: Bool {
        planId == Self.uninsuredPlanId
    }

    public static let uninsuredPlanId = "UNINSURED"

    public static var uninsured: InsurancePlan {
        InsurancePlan(
            insuranceName: "Uninsured",
            planName: "Uninsured / Cash Price",
            planId: uninsuredPlanId,
            metalLevel: "Cash",
            planType: "Discount / Coupon",
            genericCopay: 0.0,
            preferredBrandCopay: 0.0,
            nonPreferredBrandCopay: 0.0,
            specialtyCopay: 0.0,
            deductible: 0.0,
            isActive: true
        )
    }
    
    public init(
        id: UUID = UUID(),
        insuranceName: String,
        planName: String,
        planId: String = "",
        issuerId: String = "",
        metalLevel: String = "Silver",
        planType: String = "HMO",
        genericCopay: Double = 10.0,
        preferredBrandCopay: Double = 45.0,
        nonPreferredBrandCopay: Double = 90.0,
        specialtyCopay: Double = 250.0,
        deductible: Double = 0.0,
        zipCode: String = "75001",
        state: String = "TX",
        isActive: Bool = true,
        dateAdded: Date = Date()
    ) {
        self.id = id
        self.insuranceName = insuranceName
        self.planName = planName
        self.planId = planId
        self.issuerId = issuerId
        self.metalLevel = metalLevel
        self.planType = planType
        self.genericCopay = genericCopay
        self.preferredBrandCopay = preferredBrandCopay
        self.nonPreferredBrandCopay = nonPreferredBrandCopay
        self.specialtyCopay = specialtyCopay
        self.deductible = deductible
        self.zipCode = zipCode
        self.state = state
        self.isActive = isActive
        self.dateAdded = dateAdded
    }
    
    public var formattedGenericCopay: String {
        genericCopay == 0 ? "$0 Copay" : genericCopay.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }
    
    public var formattedBrandCopay: String {
        preferredBrandCopay == 0 ? "$0 Copay" : preferredBrandCopay.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }
    
    public var formattedDeductible: String {
        deductible == 0 ? "No Deductible" : deductible.formatted(.currency(code: Locale.current.currency?.identifier ?? "USD"))
    }
}

/// Persistence helper for insurance plans using UserDefaults.
public enum InsurancePlanStore {
    private static let plansKey = "insurance_plans_list"
    private static let activePlanIdKey = "active_insurance_plan_id"
    private static let lastZipKey = "user_insurance_zipcode"
    
    public static func loadPlans() -> [InsurancePlan] {
        guard let data = UserDefaults.standard.data(forKey: plansKey) else {
            let defaultPlans = [InsurancePlan.uninsured]
            savePlans(defaultPlans)
            return defaultPlans
        }
        
        guard let plans = try? JSONDecoder().decode([InsurancePlan].self, from: data) else {
            return []
        }
        
        return plans
    }
    
    public static func savePlans(_ plans: [InsurancePlan]) {
        if let data = try? JSONEncoder().encode(plans) {
            UserDefaults.standard.set(data, forKey: plansKey)
        }
    }
    
    public static func getActivePlan() -> InsurancePlan? {
        let plans = loadPlans()
        return plans.first(where: { $0.isActive }) ?? plans.first
    }
    
    public static func setActivePlan(id: UUID) {
        var plans = loadPlans()
        for i in 0..<plans.count {
            plans[i].isActive = (plans[i].id == id)
        }
        savePlans(plans)
        UserDefaults.standard.set(id.uuidString, forKey: activePlanIdKey)
    }
    
    public static func saveLastZipCode(_ zip: String) {
        UserDefaults.standard.set(zip, forKey: lastZipKey)
    }
    
    public static func getLastZipCode() -> String {
        let saved = UserDefaults.standard.string(forKey: lastZipKey) ?? "75001"
        return saved.isEmpty ? "75001" : saved
    }
}
