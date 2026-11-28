//
//  OpenFDAModels.swift
//  MedDosingApp
//
//  Created for FDA Drug Enforcement & Safety Tracking
//

import Foundation

// MARK: - Standardized Drug Candidate

/// A standardized medication option discovered via OpenFDA or ACA databases
struct StandardizedDrugCandidate: Identifiable, Hashable, Sendable {
    let id: String
    let displayName: String
    let brandName: String?
    let genericName: String?
    let dosageStrength: String?
    let route: String?
    let isACAEligible: Bool
    let category: String?

    init(
        id: String = UUID().uuidString,
        displayName: String,
        brandName: String? = nil,
        genericName: String? = nil,
        dosageStrength: String? = nil,
        route: String? = nil,
        isACAEligible: Bool = false,
        category: String? = nil
    ) {
        self.id = id
        self.displayName = displayName
        self.brandName = brandName
        self.genericName = genericName
        self.dosageStrength = dosageStrength
        self.route = route
        self.isACAEligible = isACAEligible
        self.category = category
    }

    var subtitle: String {
        var parts = [String]()
        if let generic = genericName, !generic.isEmpty, generic.localizedCaseInsensitiveCompare(displayName) != .orderedSame {
            parts.append(generic.capitalized)
        }
        if let strength = dosageStrength, !strength.isEmpty {
            parts.append(strength)
        }
        if let route = route, !route.isEmpty {
            parts.append(route.capitalized)
        }
        return parts.joined(separator: " • ")
    }
}

// MARK: - OpenFDA Enforcement (Recalls) Models

enum RecallSeverity: String, Codable, Sendable {
    case critical   // Class I: Dangerous / life-threatening
    case moderate   // Class II: Temporary or medically reversible
    case minor      // Class III: Unlikely to cause adverse health consequences
    case unknown

    var title: String {
        switch self {
        case .critical: return "Critical Health Hazard"
        case .moderate: return "Moderate Health Risk"
        case .minor: return "Low Risk / Minor Defect"
        case .unknown: return "FDA Recall Notice"
        }
    }

    var badgeText: String {
        switch self {
        case .critical: return "Class I Recall"
        case .moderate: return "Class II Recall"
        case .minor: return "Class III Recall"
        case .unknown: return "Recall Notice"
        }
    }
}

struct OpenFDARecall: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let recallNumber: String
    let reasonForRecall: String
    let status: String
    let classification: String
    let distributionPattern: String?
    let recallInitiationDate: String?
    let productDescription: String?
    let codeInfo: String?
    let recallingFirm: String?
    let voluntaryMandated: String?

    enum CodingKeys: String, CodingKey {
        case recallNumber = "recall_number"
        case reasonForRecall = "reason_for_recall"
        case status
        case classification
        case distributionPattern = "distribution_pattern"
        case recallInitiationDate = "recall_initiation_date"
        case productDescription = "product_description"
        case codeInfo = "code_info"
        case recallingFirm = "recalling_firm"
        case voluntaryMandated = "voluntary_mandated"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        recallNumber = try container.decodeIfPresent(String.self, forKey: .recallNumber) ?? UUID().uuidString
        id = recallNumber
        reasonForRecall = try container.decodeIfPresent(String.self, forKey: .reasonForRecall) ?? "No reason specified"
        status = try container.decodeIfPresent(String.self, forKey: .status) ?? "Unknown"
        classification = try container.decodeIfPresent(String.self, forKey: .classification) ?? "Class II"
        distributionPattern = try container.decodeIfPresent(String.self, forKey: .distributionPattern)
        recallInitiationDate = try container.decodeIfPresent(String.self, forKey: .recallInitiationDate)
        productDescription = try container.decodeIfPresent(String.self, forKey: .productDescription)
        codeInfo = try container.decodeIfPresent(String.self, forKey: .codeInfo)
        recallingFirm = try container.decodeIfPresent(String.self, forKey: .recallingFirm)
        voluntaryMandated = try container.decodeIfPresent(String.self, forKey: .voluntaryMandated)
    }

    init(
        id: String,
        recallNumber: String,
        reasonForRecall: String,
        status: String,
        classification: String,
        distributionPattern: String? = nil,
        recallInitiationDate: String? = nil,
        productDescription: String? = nil,
        codeInfo: String? = nil,
        recallingFirm: String? = nil,
        voluntaryMandated: String? = nil
    ) {
        self.id = id
        self.recallNumber = recallNumber
        self.reasonForRecall = reasonForRecall
        self.status = status
        self.classification = classification
        self.distributionPattern = distributionPattern
        self.recallInitiationDate = recallInitiationDate
        self.productDescription = productDescription
        self.codeInfo = codeInfo
        self.recallingFirm = recallingFirm
        self.voluntaryMandated = voluntaryMandated
    }

    var isOngoing: Bool {
        status.localizedCaseInsensitiveContains("Ongoing")
    }

    var severity: RecallSeverity {
        if classification.localizedCaseInsensitiveContains("Class I") && !classification.localizedCaseInsensitiveContains("Class II") && !classification.localizedCaseInsensitiveContains("Class III") {
            return .critical
        } else if classification.localizedCaseInsensitiveContains("Class II") {
            return .moderate
        } else if classification.localizedCaseInsensitiveContains("Class III") {
            return .minor
        }
        return .unknown
    }

    var formattedDate: String {
        guard let dateStr = recallInitiationDate, dateStr.count == 8 else {
            return recallInitiationDate ?? "Recent"
        }
        let year = dateStr.prefix(4)
        let monthStartIndex = dateStr.index(dateStr.startIndex, offsetBy: 4)
        let monthEndIndex = dateStr.index(dateStr.startIndex, offsetBy: 6)
        let month = dateStr[monthStartIndex..<monthEndIndex]
        let day = dateStr.suffix(2)

        var comps = DateComponents()
        comps.year = Int(year)
        comps.month = Int(month)
        comps.day = Int(day)

        if let date = Calendar.current.date(from: comps) {
            return date.formatted(date: .abbreviated, time: .omitted)
        }
        return "\(month)/\(day)/\(year)"
    }
}

// MARK: - OpenFDA Drug Label & Warnings

struct OpenFDAWarningInfo: Codable, Hashable, Sendable {
    let boxedWarnings: [String]
    let generalWarnings: [String]
    let doNotUse: [String]
    let stopUse: [String]
    let askDoctor: [String]
    let indicationsAndUsage: [String]

    init(
        boxedWarnings: [String] = [],
        generalWarnings: [String] = [],
        doNotUse: [String] = [],
        stopUse: [String] = [],
        askDoctor: [String] = [],
        indicationsAndUsage: [String] = []
    ) {
        self.boxedWarnings = boxedWarnings
        self.generalWarnings = generalWarnings
        self.doNotUse = doNotUse
        self.stopUse = stopUse
        self.askDoctor = askDoctor
        self.indicationsAndUsage = indicationsAndUsage
    }

    var hasBoxedWarning: Bool {
        !boxedWarnings.isEmpty
    }

    var hasAnyWarning: Bool {
        !boxedWarnings.isEmpty || !generalWarnings.isEmpty || !doNotUse.isEmpty || !stopUse.isEmpty
    }
}

// MARK: - OpenFDA FAERS Adverse Events

struct OpenFDAAdverseReaction: Identifiable, Codable, Hashable, Sendable {
    var id: String { term }
    let term: String
    let count: Int

    var formattedCount: String {
        if count >= 1_000 {
            let thousands = Double(count) / 1_000.0
            return String(format: "%.1fk reports", thousands)
        }
        return "\(count) reports"
    }

    var formattedTerm: String {
        term.capitalized
    }
}

// MARK: - Aggregated Medication Safety Report

struct MedicationSafetyReport: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let medicationID: UUID
    let medicationName: String
    let lastChecked: Date
    let recalls: [OpenFDARecall]
    let warningsInfo: OpenFDAWarningInfo?
    let topReactions: [OpenFDAAdverseReaction]

    init(
        id: UUID = UUID(),
        medicationID: UUID,
        medicationName: String,
        lastChecked: Date = .now,
        recalls: [OpenFDARecall] = [],
        warningsInfo: OpenFDAWarningInfo? = nil,
        topReactions: [OpenFDAAdverseReaction] = []
    ) {
        self.id = id
        self.medicationID = medicationID
        self.medicationName = medicationName
        self.lastChecked = lastChecked
        self.recalls = recalls
        self.warningsInfo = warningsInfo
        self.topReactions = topReactions
    }

    var activeRecalls: [OpenFDARecall] {
        recalls.filter { $0.isOngoing }
    }

    var hasActiveRecall: Bool {
        !activeRecalls.isEmpty
    }

    var highestSeverityRecall: OpenFDARecall? {
        if let critical = activeRecalls.first(where: { $0.severity == .critical }) {
            return critical
        }
        if let moderate = activeRecalls.first(where: { $0.severity == .moderate }) {
            return moderate
        }
        return activeRecalls.first
    }
}
