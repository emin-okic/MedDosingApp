//
//  OpenFDAService.swift
//  MedDosingApp
//
//  Created for OpenFDA Enforcement & Warnings API integration
//

import Foundation

actor OpenFDAService {
    static let shared = OpenFDAService()

    private let session: URLSession
    private var reportCache: [UUID: MedicationSafetyReport] = [:]
    private var recallCache: [String: [OpenFDARecall]] = [:]

    init(session: URLSession = .shared) {
        self.session = session
    }

    // MARK: - Query Sanitization

    /// Sanitizes a medication name for OpenFDA Lucene queries by stripping dosage numbers, brackets, and special characters
    func cleanSearchTerm(_ raw: String) -> String {
        var cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove parenthetical details like (Acetaminophen) or (Anastrozole Tab 1 Mg)
        if let openParen = cleaned.firstIndex(of: "(") {
            let beforeParen = cleaned[..<openParen].trimmingCharacters(in: .whitespacesAndNewlines)
            if !beforeParen.isEmpty {
                cleaned = beforeParen
            }
        }

        // Remove common dosage suffixes like "200 mg", "100mcg", "10mg/ml", "Tab", "Chew", "Cap"
        let tokensToRemove = [
            "chewable", "chew", "tablets", "tablet", "tab", "capsules", "capsule", "cap",
            "solution", "soln", "suspension", "susp", "delayed release", "extended release",
            "oral", "topical", "injection", "inj", "cream", "gel", "ointment", "ptwk"
        ]

        var words = cleaned.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }

        words = words.filter { word in
            let lower = word.lowercased()
            if tokensToRemove.contains(lower) { return false }
            // Remove pure numbers or numbers with units like 81, 10mg, 400mcg
            if Double(word) != nil { return false }
            return true
        }

        if let first = words.first, !first.isEmpty {
            return words.prefix(2).joined(separator: " ")
        }

        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Standardized Drug Autocomplete & Search

    /// Searches both local ACA preventive catalog and OpenFDA drug labeling for standardized drug names and dosages
    func searchStandardizedCandidates(query: String, limit: Int = 8) async -> [StandardizedDrugCandidate] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        var results: [StandardizedDrugCandidate] = []
        var seenNames = Set<String>()

        // 1. Check local ACA preventive database (instant offline)
        let acaMatches = ACAPreventiveDatabase.suggestions(for: trimmed, limit: 5)
        for med in acaMatches {
            let key = med.name.lowercased()
            if !seenNames.contains(key) {
                seenNames.insert(key)
                results.append(
                    StandardizedDrugCandidate(
                        id: "aca-\(med.id)",
                        displayName: med.name,
                        brandName: med.brandName,
                        genericName: med.genericName,
                        dosageStrength: nil,
                        route: nil,
                        isACAEligible: true,
                        category: med.category
                    )
                )
            }
        }

        // 2. Query OpenFDA Drug Labeling API
        let sanitized = cleanSearchTerm(trimmed)
        if !sanitized.isEmpty {
            if let fdaCandidates = await fetchOpenFDALabelSuggestions(term: sanitized, limit: limit) {
                for candidate in fdaCandidates {
                    let key = candidate.displayName.lowercased()
                    if !seenNames.contains(key) {
                        seenNames.insert(key)
                        let isAca = ACAPreventiveDatabase.isACAPreventive(name: candidate.displayName) ||
                                    (candidate.genericName != nil && ACAPreventiveDatabase.isACAPreventive(name: candidate.genericName!))
                        let updatedCandidate = StandardizedDrugCandidate(
                            id: candidate.id,
                            displayName: candidate.displayName,
                            brandName: candidate.brandName,
                            genericName: candidate.genericName,
                            dosageStrength: candidate.dosageStrength,
                            route: candidate.route,
                            isACAEligible: isAca,
                            category: candidate.category
                        )
                        results.append(updatedCandidate)
                    }
                }
            }
        }

        return Array(results.prefix(limit))
    }

    private func fetchOpenFDALabelSuggestions(term: String, limit: Int) async -> [StandardizedDrugCandidate]? {
        // Query OpenFDA label endpoint for brand_name or generic_name prefix
        let encodedTerm = term.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? term
        let urlString = "https://api.fda.gov/drug/label.json?search=(openfda.brand_name:\"\(encodedTerm)\"+openfda.generic_name:\"\(encodedTerm)\")&limit=\(limit)"

        guard let url = URL(string: urlString) else { return nil }

        do {
            let (data, response) = try await session.data(from: url)
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 404 {
                return []
            }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let results = json["results"] as? [[String: Any]] else {
                return []
            }

            var candidates = [StandardizedDrugCandidate]()
            for item in results {
                guard let openfda = item["openfda"] as? [String: Any] else { continue }
                let brands = openfda["brand_name"] as? [String] ?? []
                let generics = openfda["generic_name"] as? [String] ?? []
                let routes = openfda["route"] as? [String] ?? []

                let brand = brands.first?.capitalized
                let generic = generics.first?.capitalized
                let route = routes.first?.capitalized

                // Parse active ingredient / strength if available
                var strength: String?
                if let activeIngredients = item["active_ingredient"] as? [String], let firstIng = activeIngredients.first {
                    strength = extractStrength(from: firstIng)
                }

                let displayName = brand ?? generic ?? "Unknown Drug"

                candidates.append(
                    StandardizedDrugCandidate(
                        id: UUID().uuidString,
                        displayName: displayName,
                        brandName: brand,
                        genericName: generic,
                        dosageStrength: strength,
                        route: route,
                        isACAEligible: false,
                        category: nil
                    )
                )
            }
            return candidates
        } catch {
            return []
        }
    }

    private func extractStrength(from text: String) -> String? {
        // Look for patterns like "200 mg", "50 mcg", "10 mg/ml"
        let pattern = #"\d+(\.\d+)?\s*(mg|mcg|g|ml|mg\/ml|%)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range, in: text) else {
            return nil
        }
        return String(text[range])
    }

    // MARK: - OpenFDA Enforcement API (Recalls)

    /// Fetches recall notices for a medication using the OpenFDA Drug Enforcement API
    func fetchRecalls(
        medicationName: String,
        genericName: String? = nil,
        brandName: String? = nil
    ) async -> [OpenFDARecall] {
        let term = cleanSearchTerm(genericName ?? brandName ?? medicationName)
        guard !term.isEmpty else { return [] }

        if let cached = recallCache[term.lowercased()] {
            return cached
        }

        // Search openfda brand/generic and fallback to product_description
        let encoded = term.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? term
        let urlString = "https://api.fda.gov/drug/enforcement.json?search=(openfda.brand_name:\"\(encoded)\"+openfda.generic_name:\"\(encoded)\"+product_description:\"\(encoded)\")&limit=15"

        guard let url = URL(string: urlString) else { return [] }

        do {
            let (data, response) = try await session.data(from: url)
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 404 {
                recallCache[term.lowercased()] = []
                return []
            }

            struct EnforcementResponse: Decodable {
                let results: [OpenFDARecall]?
            }

            let decoded = try JSONDecoder().decode(EnforcementResponse.self, from: data)
            let items = decoded.results ?? []

            // Sort with ongoing recalls and Class I highest priority first, then initiation date
            let sorted = items.sorted { a, b in
                if a.isOngoing != b.isOngoing {
                    return a.isOngoing && !b.isOngoing
                }
                return (a.recallInitiationDate ?? "") > (b.recallInitiationDate ?? "")
            }

            recallCache[term.lowercased()] = sorted
            return sorted
        } catch {
            return []
        }
    }

    // MARK: - OpenFDA Event API (Adverse Reactions)

    /// Queries top patient-reported adverse reactions from the FDA Adverse Event Reporting System (FAERS)
    func fetchTopAdverseReactions(
        medicationName: String,
        genericName: String? = nil,
        brandName: String? = nil,
        limit: Int = 10
    ) async -> [OpenFDAAdverseReaction] {
        let term = cleanSearchTerm(genericName ?? brandName ?? medicationName)
        guard !term.isEmpty else { return [] }

        let encoded = term.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? term
        let urlString = "https://api.fda.gov/drug/event.json?search=(patient.drug.openfda.brand_name:\"\(encoded)\"+patient.drug.openfda.generic_name:\"\(encoded)\")&count=patient.reaction.reactionmeddrapt.exact"

        guard let url = URL(string: urlString) else { return [] }

        do {
            let (data, response) = try await session.data(from: url)
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 404 {
                return []
            }

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let results = json["results"] as? [[String: Any]] else {
                return []
            }

            var reactions = [OpenFDAAdverseReaction]()
            for item in results.prefix(limit) {
                guard let term = item["term"] as? String,
                      let count = item["count"] as? Int else { continue }
                reactions.append(OpenFDAAdverseReaction(term: term, count: count))
            }
            return reactions
        } catch {
            return []
        }
    }

    // MARK: - OpenFDA Label API (Warnings, Boxed Warnings, Usage)

    /// Fetches official FDA warnings, black box warnings, and usage instructions
    func fetchWarningInfo(
        medicationName: String,
        genericName: String? = nil,
        brandName: String? = nil
    ) async -> OpenFDAWarningInfo? {
        let term = cleanSearchTerm(genericName ?? brandName ?? medicationName)
        guard !term.isEmpty else { return nil }

        let encoded = term.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? term
        let urlString = "https://api.fda.gov/drug/label.json?search=(openfda.brand_name:\"\(encoded)\"+openfda.generic_name:\"\(encoded)\")&limit=1"

        guard let url = URL(string: urlString) else { return nil }

        do {
            let (data, response) = try await session.data(from: url)
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 404 {
                return nil
            }

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let results = json["results"] as? [[String: Any]],
                  let first = results.first else {
                return nil
            }

            let boxed = first["boxed_warning"] as? [String] ?? []
            let warnings = first["warnings"] as? [String] ?? []
            let doNotUse = first["do_not_use"] as? [String] ?? []
            let stopUse = first["stop_use"] as? [String] ?? []
            let askDoctor = first["ask_doctor"] as? [String] ?? []
            let indications = first["indications_and_usage"] as? [String] ?? []

            return OpenFDAWarningInfo(
                boxedWarnings: boxed,
                generalWarnings: warnings,
                doNotUse: doNotUse,
                stopUse: stopUse,
                askDoctor: askDoctor,
                indicationsAndUsage: indications
            )
        } catch {
            return nil
        }
    }

    // MARK: - Comprehensive Safety Report

    /// Fetches recalls, warnings, and FAERS reactions concurrently for a medication
    func fetchFullSafetyReport(
        medicationID: UUID,
        medicationName: String,
        genericName: String? = nil,
        brandName: String? = nil
    ) async -> MedicationSafetyReport {
        if let cached = reportCache[medicationID] {
            // Re-use cached if checked within last 1 hour
            if abs(cached.lastChecked.timeIntervalSinceNow) < 3600 {
                return cached
            }
        }

        async let recallsAsync = fetchRecalls(
            medicationName: medicationName,
            genericName: genericName,
            brandName: brandName
        )
        async let warningsAsync = fetchWarningInfo(
            medicationName: medicationName,
            genericName: genericName,
            brandName: brandName
        )
        async let reactionsAsync = fetchTopAdverseReactions(
            medicationName: medicationName,
            genericName: genericName,
            brandName: brandName
        )

        let (recalls, warnings, reactions) = await (recallsAsync, warningsAsync, reactionsAsync)

        let report = MedicationSafetyReport(
            medicationID: medicationID,
            medicationName: medicationName,
            lastChecked: .now,
            recalls: recalls,
            warningsInfo: warnings,
            topReactions: reactions
        )

        reportCache[medicationID] = report
        return report
    }

    /// Checks recall status across an entire collection of medications concurrently
    func checkRecallsForAll(medications: [(id: UUID, name: String, genericName: String?, brandName: String?)]) async -> [UUID: [OpenFDARecall]] {
        var results = [UUID: [OpenFDARecall]]()

        await withTaskGroup(of: (UUID, [OpenFDARecall]).self) { group in
            for med in medications {
                group.addTask {
                    let recalls = await self.fetchRecalls(
                        medicationName: med.name,
                        genericName: med.genericName,
                        brandName: med.brandName
                    )
                    return (med.id, recalls)
                }
            }

            for await (medID, recalls) in group {
                results[medID] = recalls
            }
        }

        return results
    }
}
