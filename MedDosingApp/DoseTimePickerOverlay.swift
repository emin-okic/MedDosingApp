import SwiftUI

/// Non-dismissing, GoodRx-inspired multi-select overlay for choosing dose times of day.
/// Keeps the underlying Add Medication screen visible behind a translucent backdrop so
/// tapping anywhere outside the card dismisses the popup cleanly.
public struct DoseTimePickerOverlay: View {
    @Binding var isPresented: Bool
    @Binding var selection: Set<DoseTime>
    let title: String
    let subtitle: String?
    let onChange: ((Set<DoseTime>) -> Void)?

    public init(
        isPresented: Binding<Bool>,
        selection: Binding<Set<DoseTime>>,
        title: String = "Time of day to take dose",
        subtitle: String? = "Select all that apply",
        onChange: ((Set<DoseTime>) -> Void)? = nil
    ) {
        self._isPresented = isPresented
        self._selection = selection
        self.title = title
        self.subtitle = subtitle
        self.onChange = onChange
    }

    private var orderedSelection: [DoseTime] {
        DoseTime.allCases.filter { selection.contains($0) }
    }

    private var selectionSummary: String {
        if orderedSelection.isEmpty {
            return "No dose times scheduled"
        }
        return "Selected: \(orderedSelection.map(\.title).joined(separator: ", "))"
    }

    public var body: some View {
        if isPresented {
            ZStack {
                Color.black.opacity(0.48)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        dismissOverlay()
                    }
                    .transition(.opacity)
                    .accessibilityAddTraits(.isButton)
                    .accessibilityLabel("Dismiss time of day picker")

                popupCard
                    .padding(.horizontal, 20)
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .center)))
            }
            .zIndex(50)
            .sensoryFeedback(.selection, trigger: selection)
        }
    }

    private var popupCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)

                    HStack(spacing: 8) {
                        if let subtitle, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.65))
                        }

                        Text(selection.isEmpty ? "None" : "\(selection.count) selected")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(selection.isEmpty ? .orange : .mint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(
                                (selection.isEmpty ? Color.orange : Color.mint).opacity(0.16),
                                in: Capsule()
                            )
                    }
                }

                Spacer(minLength: 8)

                Button {
                    dismissOverlay()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }

            VStack(spacing: 10) {
                Button {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                        selection.removeAll()
                        onChange?(selection)
                    }
                } label: {
                    HStack {
                        Text("No dose times")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Spacer()
                        Image(systemName: selection.isEmpty ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(selection.isEmpty ? .mint : .white.opacity(0.28))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        selection.isEmpty ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(selection.isEmpty ? Color.mint : Color.white.opacity(0.12), lineWidth: selection.isEmpty ? 1.5 : 1)
                    )
                }
                .buttonStyle(.plain)

                ForEach(DoseTime.allCases) { time in
                    doseTimeOptionRow(for: time)
                }
            }

            Divider()
                .overlay(Color.white.opacity(0.1))

            VStack(spacing: 12) {
                HStack(spacing: 6) {
                    Image(systemName: selection.isEmpty ? "exclamationmark.circle.fill" : "checkmark.shield.fill")
                        .font(.caption)
                        .foregroundStyle(selection.isEmpty ? .orange : .mint)

                    Text(selectionSummary)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selection.isEmpty ? .orange : .white.opacity(0.8))
                        .lineLimit(1)

                    Spacer()
                }

                Button {
                    dismissOverlay()
                } label: {
                    Text("Done")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.12))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(Color.mint, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(
            Color(red: 0.07, green: 0.12, blue: 0.18),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.55), radius: 28, x: 0, y: 14)
        .onTapGesture {
            // Absorb taps inside the card so only outside taps dismiss the popup.
        }
    }

    private func doseTimeOptionRow(for time: DoseTime) -> some View {
        let isSelected = selection.contains(time)

        return Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                toggle(time)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: time.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? Color(red: 0.04, green: 0.08, blue: 0.12) : .white.opacity(0.75))
                    .frame(width: 38, height: 38)
                    .background(
                        isSelected ? Color.mint : Color.white.opacity(0.09),
                        in: Circle()
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(time.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)

                    Text("Suggested reminder • \(time.displayTime)")
                        .font(.caption)
                        .foregroundStyle(isSelected ? .mint.opacity(0.92) : .white.opacity(0.6))
                }

                Spacer(minLength: 8)

                if isSelected {
                    HStack(spacing: 5) {
                        Text("Selected")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.mint)
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.mint)
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                } else {
                    Image(systemName: "circle")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.28))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                isSelected ? Color.mint.opacity(0.16) : Color.white.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? Color.mint : Color.white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(time.title), \(time.displayTime)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func toggle(_ time: DoseTime) {
        if selection.contains(time) {
            selection.remove(time)
        } else {
            selection.insert(time)
        }
        onChange?(selection)
    }

    private func dismissOverlay() {
        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
            isPresented = false
        }
    }
}
