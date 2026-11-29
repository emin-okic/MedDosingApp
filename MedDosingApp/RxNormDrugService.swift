import Foundation

/// Searches the National Library of Medicine's free RxNorm terminology service.
/// Returned concepts use RxCUI identifiers, a national standard for clinical drugs.
struct RxNormDrugService: Sendable {
    static let shared = RxNormDrugService()

    private struct Response: Decodable {
        let approximateGroup: Group?
    }

    private struct Group: Decodable {
        let candidate: [Candidate]?
    }

    private struct Candidate: Decodable {
        let rxcui: String
        let name: String?
        let score: String?
    }

    func search(query: String, limit: Int = 3) async -> [PrescriptionDrug] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard term.count >= 2,
              let encodedTerm = term.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://rxnav.nlm.nih.gov/REST/approximateTerm.json?term=\(encodedTerm)&maxEntries=\(limit)") else {
            return []
        }

        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard !Task.isCancelled,
                  let httpResponse = response as? HTTPURLResponse,
                  httpResponse.statusCode == 200,
                  let candidates = try JSONDecoder().decode(Response.self, from: data).approximateGroup?.candidate else {
                return []
            }

            return candidates.prefix(limit).compactMap { candidate in
                guard let name = candidate.name, !name.isEmpty else { return nil }
                return PrescriptionDrug(
                    id: "rxnorm-\(candidate.rxcui)",
                    name: name,
                    genericName: name,
                    category: "RxNorm",
                    subcategory: "National drug terminology",
                    tier: .generic,
                    typicalRetailPrice: 50.0,
                    rxcui: candidate.rxcui,
                    details: "RxNorm suggestion. Coverage tier and price are estimated until confirmed by the plan."
                )
            }
        } catch {
            return []
        }
    }
}
