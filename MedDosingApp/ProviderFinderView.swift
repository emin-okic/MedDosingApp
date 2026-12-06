import SwiftUI

struct NPPESProvider: Identifiable, Decodable, Sendable {
    let id: String
    let basic: Basic
    let addresses: [Address]
    let taxonomies: [Taxonomy]

    struct Basic: Decodable, Sendable {
        let firstName: String?
        let lastName: String?
        let organizationName: String?
        let credential: String?

        enum CodingKeys: String, CodingKey {
            case firstName = "first_name"
            case lastName = "last_name"
            case organizationName = "organization_name"
            case credential
        }
    }

    struct Address: Decodable, Sendable {
        let addressPurpose: String?
        let address1: String?
        let city: String?
        let state: String?
        let postalCode: String?
        let telephoneNumber: String?

        enum CodingKeys: String, CodingKey {
            case addressPurpose = "address_purpose"
            case address1 = "address_1"
            case city
            case state
            case postalCode = "postal_code"
            case telephoneNumber = "telephone_number"
        }
    }

    struct Taxonomy: Decodable, Sendable {
        let description: String?
        let primary: Bool?
    }

    var displayName: String {
        if let organizationName = basic.organizationName, !organizationName.isEmpty {
            return organizationName
        }

        let name = [basic.firstName, basic.lastName]
            .compactMap { $0 }
            .joined(separator: " ")

        return name.isEmpty ? "Healthcare provider" : name
    }

    var credentialText: String? {
        basic.credential?.isEmpty == false ? basic.credential : nil
    }

    var primaryTaxonomy: String? {
        taxonomies.first(where: { $0.primary == true })?.description
            ?? taxonomies.first?.description
    }

    var practiceAddress: Address? {
        addresses.first(where: { $0.addressPurpose == "LOCATION" }) ?? addresses.first
    }

    var phoneNumber: String? {
        practiceAddress?.telephoneNumber
    }

    var formattedAddress: String? {
        guard let address = practiceAddress else { return nil }

        let cityState = [address.city, address.state]
            .compactMap { $0 }
            .joined(separator: ", ")

        let result = [address.address1, cityState, address.postalCode]
            .compactMap { value in
                guard let value, !value.isEmpty else { return nil }
                return value
            }
            .joined(separator: " ")

        return result.isEmpty ? nil : result
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        basic = try container.decode(Basic.self, forKey: .basic)
        addresses = try container.decodeIfPresent([Address].self, forKey: .addresses) ?? []
        taxonomies = try container.decodeIfPresent([Taxonomy].self, forKey: .taxonomies) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case id = "number"
        case basic
        case addresses
        case taxonomies
    }
}

struct NPPESProviderResponse: Decodable, Sendable {
    let results: [NPPESProvider]
}

struct NPPESProviderService: Sendable {
    private let endpointString = "https://npiregistry.cms.hhs.gov/api/"

    func search(zipCode: String, specialty: String) async throws -> [NPPESProvider] {
        guard let endpoint = URL(string: endpointString) else {
            throw NPPESProviderError.invalidURL
        }

        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)
        var queryItems = [
            URLQueryItem(name: "version", value: "2.1"),
            URLQueryItem(name: "postal_code", value: zipCode),
            URLQueryItem(name: "limit", value: "50")
        ]

        if !specialty.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            queryItems.append(URLQueryItem(name: "taxonomy_description", value: specialty))
        }

        components?.queryItems = queryItems

        guard let url = components?.url else {
            throw NPPESProviderError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              200..<300 ~= httpResponse.statusCode else {
            throw NPPESProviderError.invalidResponse
        }

        do {
            return try JSONDecoder().decode(NPPESProviderResponse.self, from: data).results
        } catch {
            throw NPPESProviderError.invalidData
        }
    }
}

enum NPPESProviderError: LocalizedError {
    case invalidURL
    case invalidResponse
    case invalidData

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The provider search URL could not be created."
        case .invalidResponse:
            return "The provider directory is temporarily unavailable."
        case .invalidData:
            return "The provider directory returned an unexpected response."
        }
    }
}

struct ProviderFinderView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var zipCode = ""
    @State private var specialty = ""
    @State private var providers: [NPPESProvider] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var hasSearched = false
    @State private var selectedProvider: NPPESProvider?

    private let service = NPPESProviderService()

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 12) {
                    introductionCard
                    searchCard
                    resultsSection
                        .frame(maxHeight: .infinity, alignment: .top)
                    sourceNote
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 8)
                .frame(maxHeight: .infinity, alignment: .top)
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.mint)
                            .frame(width: 30, height: 30)
                            .background(.white.opacity(0.08), in: Circle())
                    }
                    .accessibilityLabel("Close find care")
                }
            }
            .tint(.mint)
        }
        .preferredColorScheme(.dark)
        .sheet(item: $selectedProvider) { provider in
            ProviderDetailView(provider: provider)
        }
    }

    private var introductionCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "cross.case.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.mint)
                .frame(width: 40, height: 40)
                .background(.mint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text("Find care nearby")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)

                Text("Search the CMS NPI directory by ZIP and specialty.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color.mint.opacity(0.18), Color.white.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        )
    }

    private var searchCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                providerSearchField("ZIP code", text: $zipCode, keyboardType: .numberPad)
                    .frame(width: 96)

                providerSearchField("Specialty", text: $specialty, keyboardType: .default)

                Button {
                    Task { await searchProviders() }
                } label: {
                    Group {
                        if isLoading {
                            ProgressView()
                                .tint(Color(red: 0.04, green: 0.08, blue: 0.12))
                        } else {
                            Image(systemName: "magnifyingglass")
                        }
                    }
                    .frame(width: 44, height: 44)
                    .background(Color.mint, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                }
                .disabled(isLoading)
                .accessibilityLabel(isLoading ? "Searching" : "Find providers")
            }
        }
        .padding(12)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.white.opacity(0.1), lineWidth: 1)
        )
    }

    private func providerSearchField(
        _ placeholder: String,
        text: Binding<String>,
        keyboardType: UIKeyboardType
    ) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(keyboardType)
            .textInputAutocapitalization(keyboardType == .default ? .words : .never)
            .submitLabel(.search)
            .onSubmit {
                Task { await searchProviders() }
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(.white.opacity(0.12), lineWidth: 1)
            )
    }

    @ViewBuilder
    private var resultsSection: some View {
        if isLoading {
            ProgressView("Loading providers…")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
                .foregroundStyle(.white.opacity(0.7))
        } else if let errorMessage {
            ContentUnavailableView(
                "Search unavailable",
                systemImage: "exclamationmark.triangle",
                description: Text(errorMessage)
            )
            .foregroundStyle(.white.opacity(0.8))
        } else if hasSearched && providers.isEmpty {
            ContentUnavailableView(
                "No providers found",
                systemImage: "person.2.slash",
                description: Text("Try a nearby ZIP code or a broader specialty.")
            )
            .foregroundStyle(.white.opacity(0.8))
        } else if !providers.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Nearby providers")
                            .font(.headline)
                            .foregroundStyle(.white)

                        Text("Tap a provider to see contact details")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.52))
                    }

                    Spacer()

                    Text("\(providers.count) results")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.mint)
                }

                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(spacing: 10) {
                        ForEach(providers) { provider in
                            ProviderResultRow(provider: provider) {
                                selectedProvider = provider
                            }
                        }
                    }
                    .padding(.trailing, 2)
                }
                .frame(maxHeight: .infinity)
                .scrollIndicatorsFlash(onAppear: true)
            }
        }
    }

    private var sourceNote: some View {
        Text("Source: CMS NPPES. Directory information is reported by providers and may be incomplete. An NPI does not confirm licensure, insurance participation, appointment availability, or quality of care.")
            .font(.caption2)
            .foregroundStyle(.white.opacity(0.48))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 8)
    }

    private func searchProviders() async {
        let normalizedZip = zipCode.trimmingCharacters(in: .whitespacesAndNewlines)

        guard normalizedZip.range(of: #"^\d{5}$"#, options: .regularExpression) != nil else {
            errorMessage = "Enter a valid five-digit ZIP code."
            providers = []
            hasSearched = true
            return
        }

        isLoading = true
        errorMessage = nil
        hasSearched = true

        do {
            providers = try await service.search(zipCode: normalizedZip, specialty: specialty)
        } catch is CancellationError {
            return
        } catch {
            providers = []
            errorMessage = error.localizedDescription
        }

        isLoading = false
    }
}

struct ProviderResultRow: View {
    let provider: NPPESProvider
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 12) {
                Image(systemName: "stethoscope")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.mint)
                    .frame(width: 34, height: 34)
                    .background(.mint.opacity(0.14), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(provider.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(provider.primaryTaxonomy ?? "Healthcare provider")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)

                    if let address = provider.practiceAddress,
                       let city = address.city,
                       let state = address.state {
                        Text("\(city), \(state)")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.48))
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.mint.opacity(0.85))
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(.white.opacity(0.1), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(provider.displayName), \(provider.primaryTaxonomy ?? "healthcare provider")")
        .accessibilityHint("Double tap to view provider details")
    }
}

struct ProviderDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var showingMapConfirmation = false

    let provider: NPPESProvider

    private var mapsURL: URL? {
        guard let address = provider.formattedAddress else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [URLQueryItem(name: "address", value: address)]
        return components?.url
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.04, green: 0.08, blue: 0.12)
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "stethoscope")
                                .font(.title2.weight(.semibold))
                                .foregroundStyle(.mint)
                                .frame(width: 52, height: 52)
                                .background(.mint.opacity(0.14), in: Circle())

                            Text(provider.displayName)
                                .font(.title2.weight(.bold))
                                .foregroundStyle(.white)

                            if let credential = provider.credentialText {
                                Text(credential)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.mint)
                            }

                            Text(provider.primaryTaxonomy ?? "Healthcare provider")
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.68))
                        }
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            LinearGradient(
                                colors: [Color.mint.opacity(0.18), Color.white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .stroke(.white.opacity(0.12), lineWidth: 1)
                        )

                        VStack(alignment: .leading, spacing: 14) {
                            Text("Contact")
                                .font(.headline)
                                .foregroundStyle(.white)

                            if let address = provider.practiceAddress {
                                Button {
                                    showingMapConfirmation = true
                                } label: {
                                    HStack(alignment: .top, spacing: 10) {
                                        Image(systemName: "mappin.and.ellipse")
                                            .foregroundStyle(.mint)
                                            .frame(width: 22)

                                        VStack(alignment: .leading, spacing: 3) {
                                            if let street = address.address1, !street.isEmpty {
                                                Text(street)
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundStyle(.white)
                                            }

                                            if let city = address.city, let state = address.state {
                                                Text("\(city), \(state)")
                                                    .font(.subheadline)
                                                    .foregroundStyle(.white.opacity(0.75))
                                            }

                                            if let postalCode = address.postalCode, !postalCode.isEmpty {
                                                Text(postalCode)
                                                    .font(.subheadline)
                                                    .foregroundStyle(.white.opacity(0.75))
                                            }

                                            Text("Tap to open in Maps")
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(.mint)
                                        }

                                        Spacer(minLength: 8)

                                        Image(systemName: "arrow.up.right")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.mint.opacity(0.85))
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Open provider address in Maps")
                                .accessibilityHint("Double tap to choose a maps app")
                            }

                            if let phone = provider.phoneNumber,
                               let phoneURL = URL(string: "tel:\(phone.filter { $0.isNumber })") {
                                Link(destination: phoneURL) {
                                    Label(phone, systemImage: "phone.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.mint)
                                }
                            }

                            Text("NPI \(provider.id)")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(.white.opacity(0.1), lineWidth: 1)
                        )

                        Text("NPPES directory data is provider-reported. Confirm licensing, insurance participation, availability, and credentials before scheduling care.")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.5))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(20)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .navigationTitle("Provider Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.mint)
                            .frame(width: 30, height: 30)
                            .background(.white.opacity(0.08), in: Circle())
                    }
                    .accessibilityLabel("Close provider details")
                }
            }
            .confirmationDialog(
                "Open this address in Maps?",
                isPresented: $showingMapConfirmation,
                titleVisibility: .visible
            ) {
                Button("Open in Maps") {
                    if let mapsURL {
                        openURL(mapsURL)
                    }
                }
                Button("Cancel", role: .cancel) {}
            }
            .tint(.mint)
        }
        .preferredColorScheme(.dark)
    }
}
