import SwiftUI

struct PanelCard<Content: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content
        }
        .panelCardStyle()
    }
}

extension View {
    func panelCardStyle() -> some View {
        modifier(GlassCardModifier())
    }
}

private struct GlassCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        content
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                colorScheme == .dark ? Color.white.opacity(0.085) : Color.white.opacity(0.62),
                in: shape
            )
            .overlay {
                shape.strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.11) : Color.white.opacity(0.85),
                    lineWidth: 0.75
                )
            }
            .shadow(color: colorScheme == .dark ? .clear : Color.black.opacity(0.04), radius: 6, y: 2)
    }
}

/// Control Center style capsule slider with embedded SF Symbol icon.
struct CapsuleSlider: View {
    let label: String
    let symbol: String
    var symbolColor: Color = Color(white: 0.14)
    let value: Double
    var range: ClosedRange<Double> = 0...1
    var step: Double = 0.01
    var liveCommit = false
    var isDisabled = false
    let onCommit: (Double) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var draft: Double?

    private var shown: Double { draft ?? value }

    private var fraction: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(1, max(0, (shown - range.lowerBound) / span))
    }

    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            let width = max(height, geometry.size.width)
            let fillWidth = max(height, width * fraction)
            let trackShape = Capsule(style: .continuous)

            ZStack(alignment: .leading) {
                trackShape
                    .fill(colorScheme == .dark ? Color.black.opacity(0.32) : Color.black.opacity(0.085))
                trackShape
                    .fill(colorScheme == .dark ? Color.white.opacity(0.92) : Color.white)
                    .frame(width: fillWidth)
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.12 : 0.14), radius: 2, y: 1)

                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(symbolColor)
                    .frame(width: height, height: height)
                    .accessibilityHidden(true)
            }
            .overlay {
                trackShape.strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.12) : Color.white.opacity(0.65),
                    lineWidth: 0.75
                )
            }
            .contentShape(trackShape)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        guard !isDisabled else { return }
                        let raw = min(1, max(0, gesture.location.x / width))
                        let mapped = range.lowerBound + raw * (range.upperBound - range.lowerBound)
                        let stepped = step > 0 ? (mapped / step).rounded() * step : mapped
                        let clamped = min(range.upperBound, max(range.lowerBound, stepped))
                        draft = clamped
                        if liveCommit { onCommit(clamped) }
                    }
                    .onEnded { _ in
                        guard !isDisabled, let final = draft else { return }
                        draft = nil
                        onCommit(final)
                    }
            )
        }
        .frame(height: 26)
        .opacity(isDisabled ? 0.48 : 1)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(shown.formatted(.percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { direction in
            guard !isDisabled else { return }
            let delta = max(step, 0.05) * (direction == .increment ? 1 : -1)
            let next = min(range.upperBound, max(range.lowerBound, shown + delta))
            onCommit(next)
        }
    }
}

/// Interactive Control Center tile for the 2x2 home grid.
struct ControlTile: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    var badge: String? = nil
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 28, height: 28)
                        .background(tint.opacity(colorScheme == .dark ? 0.22 : 0.16), in: Circle())
                        .accessibilityHidden(true)
                    Spacer(minLength: 4)
                    if let badge {
                        Text(badge)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(tint.opacity(colorScheme == .dark ? 0.2 : 0.13), in: Capsule())
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                colorScheme == .dark
                    ? Color.white.opacity(hovered ? 0.14 : 0.085)
                    : Color.white.opacity(hovered ? 0.86 : 0.62),
                in: shape
            )
            .overlay {
                shape.strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.11) : Color.white.opacity(0.85),
                    lineWidth: 0.75
                )
            }
            .shadow(color: colorScheme == .dark ? .clear : Color.black.opacity(0.04), radius: 6, y: 2)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityLabel("\(title), \(subtitle)")
    }
}

struct StatusPillToggle: View {
    let title: String
    let isOn: Bool
    var tint: Color = .orange
    var isDisabled = false
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isOn ? (tint == .orange ? Color(white: 0.1) : .white) : .primary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    isOn
                        ? tint
                        : (colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.07)),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.45 : 1)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
