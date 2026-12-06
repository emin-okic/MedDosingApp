import SwiftUI

/// Drop-in field that looks like a GoodRx form row and presents a non-dismissing
/// overlay to select time(s) of day. Use inside your Add Med screen.
public struct DoseTimeField: View {
    @Binding var selectedTimes: [DoseTime]
    @State private var isOverlayPresented: Bool = false

    public init(selectedTimes: Binding<[DoseTime]>) {
        self._selectedTimes = selectedTimes
    }

    public var body: some View {
        ZStack(alignment: .bottom) {
            fieldRow
            DoseTimePickerOverlay(
                isPresented: $isOverlayPresented,
                selectionArray: $selectedTimes,
                title: "Time of day to take dose",
                subtitle: "Select all that apply"
            ) { _ in }
        }
    }

    private var fieldRow: some View {
        Button {
            withAnimation { isOverlayPresented = true }
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Time of day to take dose")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.7))

                    if selectedTimes.isEmpty {
                        Text("Select times")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                    } else {
                        FlowLayout(alignment: .leading, spacing: 6) {
                            ForEach(displayOrdered(selectedTimes), id: \.self) { t in
                                HStack(spacing: 4) {
                                    Image(systemName: symbol(for: t))
                                        .font(.system(size: 10, weight: .bold))
                                    Text(displayName(for: t))
                                        .font(.system(size: 11, weight: .bold))
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.mint.opacity(0.2), in: Capsule())
                                .foregroundStyle(.mint)
                            }
                        }
                    }
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.down")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white.opacity(0.6))
            }
            .padding(14)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(.white.opacity(0.12), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Time of day field")
    }

    // MARK: - Helpers

    private func displayOrdered(_ times: [DoseTime]) -> [DoseTime] {
        DoseTimePickerOverlayAdapters.sortForDisplay(times)
    }

    private func displayName(for t: DoseTime) -> String {
        let raw = String(describing: t).lowercased()
        if raw.contains("morning") { return "Morning" }
        if raw.contains("afternoon") || raw.contains("noon") || raw.contains("midday") { return "Afternoon" }
        if raw.contains("evening") { return "Evening" }
        if raw.contains("night") || raw.contains("bedtime") { return "Night" }
        return String(describing: t).replacingOccurrences(of: "_", with: " ").capitalized
    }

    private func symbol(for t: DoseTime) -> String {
        let name = displayName(for: t).lowercased()
        switch name {
        case "morning": return "sunrise.fill"
        case "afternoon": return "sun.max.fill"
        case "evening": return "sunset.fill"
        case "night": return "moon.stars.fill"
        default: return "clock.fill"
        }
    }
}

// MARK: - Lightweight Flow Layout for chips

/// A simple wrapping layout for chip rows.
/// Not public API; used internally by `DoseTimeField`.
struct FlowLayout<Content: View>: View {
    let alignment: HorizontalAlignment
    let spacing: CGFloat
    @ViewBuilder var content: Content

    init(alignment: HorizontalAlignment = .leading, spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        GeometryReader { geo in
            self.generateContent(in: geo.size.width)
        }
        .frame(minHeight: 0)
    }

    private func generateContent(in availableWidth: CGFloat) -> some View {
        var width: CGFloat = 0
        var height: CGFloat = 0

        return ZStack(alignment: Alignment(horizontal: alignment, vertical: .top)) {
            content
                .alignmentGuide(.leading) { d in
                    if (width + d.width > availableWidth) {
                        width = 0
                        height -= d.height + spacing
                    }
                    let result = width
                    width += d.width + spacing
                    return result
                }
                .alignmentGuide(.top) { _ in height }
        }
    }
}
