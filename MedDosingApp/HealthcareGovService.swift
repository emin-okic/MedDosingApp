import Foundation

/// Service interacting with the CMS HealthCare.gov Developer API.
final class HealthcareGovService: Sendable {
    static let shared = HealthcareGovService()
    
    /// Read the credential from the scheme environment while developing or from the
    /// app's Info.plist at runtime. Never commit a Healthcare.gov credential to source.
    private static var apiKey: String? {
        let key = ProcessInfo.processInfo.environment["HEALTHCARE_GOV_API_KEY"]
            ?? Bundle.main.object(forInfoDictionaryKey: "HEALTHCARE_GOV_API_KEY") as? String
        guard let key, !key.isEmpty, !key.hasPrefix("$(") else { return nil }
        return key
    }
    private static let baseURL = "https://marketplace.api.healthcare.gov/api/v1"
    
    private init() {}
    
    // MARK: - API DTOs
    
    struct CMSCounty: Codable, Sendable {
        let zipcode: String
        let name: String
        let fips: String
        let state: String
    }
    
    private struct CMSCountiesResponse: Codable {
        let counties: [CMSCounty]
    }
    
    struct CMSBenefitCostSharing: Codable, Sendable {
        let copay_amount: Double?
        let coinsurance_rate: Double?
        let network_tier: String?
        let display_string: String?
        let benefit_before_deductible: String?
    }
    
    struct CMSBenefit: Codable, Sendable {
        let type: String?
        let name: String?
        let covered: Bool?
        let cost_sharings: [CMSBenefitCostSharing]?
    }
    
    struct CMSIssuer: Codable, Sendable {
        let id: String?
        let name: String?
        let state: String?
    }
    
    struct CMSDeductible: Codable, Sendable {
        let amount: Double?
        let network_tier: String?
        let individual: Bool?
    }
    
    struct CMSPlanDTO: Codable, Sendable {
        let id: String
        let name: String
        let metal_level: String?
        let type: String?
        let issuer: CMSIssuer?
        let benefits: [CMSBenefit]?
        let deductibles: [CMSDeductible]?
    }
    
    struct CMSFacet: Codable, Sendable {
        let value: String
        let count: Int?
    }
    
    struct CMSFacetGroup: Codable, Sendable {
        let name: String
        let facets: [CMSFacet]
    }
    
    struct CMSPlanSearchResponse: Codable, Sendable {
        let plans: [CMSPlanDTO]
        let total: Int?
        let facet_groups: [CMSFacetGroup]?
    }
    
    struct CMSDrugItem: Codable, Sendable {
        let rxcui: String
        let name: String?
        let full_name: String?
        let strength: String?
        let route: String?
    }
    
    struct CMSDrugCoverageItem: Codable, Sendable {
        let rxcui: String
        let plan_id: String
        let coverage: String // e.g. "Covered", "GenericCovered", "NotCovered"
        let generic_rxcui: String?
    }
    
    struct CMSDrugCoverageResponse: Codable, Sendable {
        let coverage: [CMSDrugCoverageItem]
    }
    
    // MARK: - County Lookup
    
    /// Resolves the county FIPS code and state for a 5-digit ZIP code.
    func resolveCounty(zipcode: String) async throws -> CMSCounty? {
        let cleanZip = zipcode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanZip.count == 5, cleanZip.allSatisfy({ $0.isNumber }) else {
            return nil
        }
        
        guard let apiKey = Self.apiKey,
              let url = URL(string: "\(Self.baseURL)/counties/by/zip/\(cleanZip)?apikey=\(apiKey)") else {
            return nil
        }
        
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            return nil
        }
        
        let decoded = try JSONDecoder().decode(CMSCountiesResponse.self, from: data)
        return decoded.counties.first
    }
    
    // MARK: - Plan Search
    
    /// Searches health plans in the user's rating area using the Healthcare.gov API.
    /// Filters by insurance/carrier name if supplied.
    func searchPlans(insuranceName: String = "", zipcode: String = "75001") async throws -> [InsurancePlan] {
        let cleanZip = zipcode.trimmingCharacters(in: .whitespacesAndNewlines)
        let zipToUse = cleanZip.count == 5 ? cleanZip : "75001"
        
        // 1. Resolve county
        let county = try await resolveCounty(zipcode: zipToUse)
        let state = county?.state ?? "TX"
        let fips = county?.fips ?? "48113"
        
        // 2. Build search payload
        guard let apiKey = Self.apiKey,
              let url = URL(string: "\(Self.baseURL)/plans/search?apikey=\(apiKey)") else {
            return []
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let calendar = Calendar.current
        let calendarYear = calendar.component(.year, from: Date())
        // Marketplace plan years roll over during open enrollment in November.
        let currentYear = calendar.component(.month, from: Date()) >= 11 ? calendarYear + 1 : calendarYear
        var payload: [String: Any] = [
            "place": [
                "zipcode": zipToUse,
                "countyfips": fips,
                "state": state
            ],
            "market": "Individual",
            "year": currentYear,
            "limit": 50
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            // Retry the current calendar year if the next plan year is not yet
            // available from the Marketplace API.
            if currentYear != calendarYear {
                payload["year"] = calendarYear
                request.httpBody = try JSONSerialization.data(withJSONObject: payload)
                let (retryData, retryResponse) = try await URLSession.shared.data(for: request)
                if let retryHttp = retryResponse as? HTTPURLResponse, retryHttp.statusCode == 200 {
                    return parsePlansResponse(retryData, zipCode: zipToUse, state: state, filterName: insuranceName)
                }
            }
            return []
        }
        
        return parsePlansResponse(data, zipCode: zipToUse, state: state, filterName: insuranceName)
    }
    
    private func parsePlansResponse(_ data: Data, zipCode: String, state: String, filterName: String) -> [InsurancePlan] {
        guard let searchResponse = try? JSONDecoder().decode(CMSPlanSearchResponse.self, from: data) else {
            return []
        }
        
        let trimmedFilter = filterName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        var plans: [InsurancePlan] = []
        
        for dto in searchResponse.plans {
            let issuerName = dto.issuer?.name ?? "Unknown Carrier"
            let planName = dto.name
            
            // Check filter
            if !trimmedFilter.isEmpty {
                let normalizedIssuer = issuerName.lowercased()
                let isBlueCrossQuery = trimmedFilter.contains("blue cross") || trimmedFilter.contains("blue shield")
                let matchesIssuer = normalizedIssuer.contains(trimmedFilter) ||
                    (isBlueCrossQuery && normalizedIssuer.contains("wellmark"))
                let matchesPlan = planName.lowercased().contains(trimmedFilter)
                if !matchesIssuer && !matchesPlan {
                    continue
                }
            }
            
            // Extract Drug Benefits
            var genericCopay: Double = 10.0
            var brandCopay: Double = 45.0
            var nonPrefCopay: Double = 90.0
            var specialtyCopay: Double = 250.0
            
            if let benefits = dto.benefits {
                for b in benefits {
                    guard let bType = b.type?.uppercased() else { continue }
                    let inNetCS = b.cost_sharings?.first(where: {
                        ($0.network_tier ?? "").contains("In-Network") &&
                        !($0.network_tier ?? "").contains("Tier 2")
                    })
                    let copay = inNetCS?.copay_amount ?? 0.0
                    
                    if bType == "GENERIC_DRUGS" {
                        genericCopay = copay
                    } else if bType == "PREFERRED_BRAND_DRUGS" {
                        brandCopay = copay > 0 ? copay : 45.0
                    } else if bType == "NON_PREFERRED_BRAND_DRUGS" {
                        nonPrefCopay = copay > 0 ? copay : 90.0
                    } else if bType == "SPECIALTY_DRUGS" {
                        specialtyCopay = copay > 0 ? copay : 250.0
                    }
                }
            }
            
            // Extract Deductible
            var deductibleAmount: Double = 0.0
            if let deductibles = dto.deductibles {
                let indDed = deductibles.first(where: {
                    ($0.individual == true) &&
                    ($0.network_tier ?? "").contains("In-Network") &&
                    !($0.network_tier ?? "").contains("Tier 2")
                })
                deductibleAmount = indDed?.amount ?? deductibles.first?.amount ?? 0.0
            }
            
            let plan = InsurancePlan(
                insuranceName: issuerName,
                planName: planName,
                planId: dto.id,
                issuerId: dto.issuer?.id ?? "",
                metalLevel: dto.metal_level ?? "Silver",
                planType: dto.type ?? "HMO",
                genericCopay: genericCopay,
                preferredBrandCopay: brandCopay,
                nonPreferredBrandCopay: nonPrefCopay,
                specialtyCopay: specialtyCopay,
                deductible: deductibleAmount,
                zipCode: zipCode,
                state: state,
                isActive: false
            )
            plans.append(plan)
        }
        
        return plans
    }
    
    // MARK: - Drug Autocomplete & Formulary Coverage
    
    /// Searches RxNorm drugs via Healthcare.gov drug autocomplete.
    func autocompleteDrug(query: String) async -> [CMSDrugItem] {
        let cleanQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanQuery.isEmpty else { return [] }
        guard let apiKey = Self.apiKey,
              let encoded = cleanQuery.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "\(Self.baseURL)/drugs/autocomplete?q=\(encoded)&apikey=\(apiKey)") else {
            return []
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return [] }
            return (try? JSONDecoder().decode([CMSDrugItem].self, from: data)) ?? []
        } catch {
            return []
        }
    }
    
    /// Queries the plan's formulary on Healthcare.gov to determine the copay for a medication.
    func calculateDrugPrice(medicationName: String, plan: InsurancePlan) async -> Double {
        // Uninsured users pay the catalog's cash price. This is also the value
        // that can be compared against a pharmacy coupon such as GoodRx.
        if plan.isUninsured {
            return PrescriptionDrugDatabase.findMatch(for: medicationName)?.typicalRetailPrice ?? 0.0
        }

        // 1. If it's an ACA Preventive Drug, federal law & app guidelines mandate $0 copay.
        if ACAPreventiveDatabase.isACAPreventive(name: medicationName) {
            return 0.0
        }
        
        // 2. The Marketplace API reports formulary coverage, not pharmacy-specific
        // prices. Use the known drug's plan tier for an actionable estimate first.
        if let drug = PrescriptionDrugDatabase.findMatch(for: medicationName) {
            return drug.estimatePrice(plan: plan).copay
        }

        // 3. Query autocomplete for the drug RxCUI when its tier is unknown.
        let drugs = await autocompleteDrug(query: medicationName)
        guard let firstDrug = drugs.first, !plan.planId.isEmpty else {
            // Default to plan's generic copay
            return plan.genericCopay
        }
        
        // 4. Query formulary coverage
        guard let apiKey = Self.apiKey,
              let covUrl = URL(string: "\(Self.baseURL)/drugs/covered?drugs=\(firstDrug.rxcui)&planids=\(plan.planId)&apikey=\(apiKey)") else {
            return plan.genericCopay
        }
        
        do {
            let (covData, covResp) = try await URLSession.shared.data(from: covUrl)
            guard let http = covResp as? HTTPURLResponse, http.statusCode == 200,
                  let decoded = try? JSONDecoder().decode(CMSDrugCoverageResponse.self, from: covData),
                  let item = decoded.coverage.first else {
                return plan.genericCopay
            }
            
            switch item.coverage {
            case "GenericCovered":
                return plan.genericCopay
            case "Covered":
                // If it has generic_rxcui matching or name indicates brand, return brand copay; else generic
                if let fullName = firstDrug.full_name?.lowercased(),
                   fullName.contains("[") && fullName.contains("]") {
                    return plan.preferredBrandCopay
                }
                return plan.genericCopay
            default:
                // NotCovered or standard
                return plan.genericCopay
            }
        } catch {
            return plan.genericCopay
        }
    }
    
    // MARK: - Medication Price Synchronization
    
    /// Updates all logged medications' prices based on the provided insurance plan.
    /// Crucial requirement: ACA preventive drugs and $0 copay drugs maintain $0 copay.
    /// All other medications update to what their price would be on the insurance plan.
    func syncMedicationsWithPlan(
        medications: [Medication],
        plan: InsurancePlan
    ) async -> (updatedMedications: [Medication], updatedCount: Int, preservedCount: Int) {
        var results: [Medication] = []
        var updatedCount = 0
        var preservedCount = 0
        
        for med in medications {
            var updated = med
            
            if plan.isUninsured {
                // Cash pricing should apply to every catalog medication, including
                // drugs that are $0 only when covered as ACA preventive care.
                if let drug = PrescriptionDrugDatabase.findMatch(for: updated.name) {
                    updated.monthlyCost = drug.typicalRetailPrice
                    updatedCount += 1
                } else {
                    // Keep a manually entered price when no local cash-price match exists.
                    preservedCount += 1
                }
            } else if updated.isACAPreventive || ACAPreventiveDatabase.isACAPreventive(name: updated.name) {
                updated.monthlyCost = 0.0
                preservedCount += 1
            } else {
                let planPrice = await calculateDrugPrice(medicationName: updated.name, plan: plan)
                updated.monthlyCost = planPrice
                updatedCount += 1
            }
            results.append(updated)
        }
        
        return (results, updatedCount, preservedCount)
    }
}
