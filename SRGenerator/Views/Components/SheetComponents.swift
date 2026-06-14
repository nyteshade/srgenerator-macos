import SwiftUI

/// A titled card used to group a section of the character sheet.
struct SectionCard<Content: View>: View {
    let title: String
    var systemImage: String? = nil
    var accessory: AnyView? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage).foregroundStyle(.secondary)
                }
                Text(title)
                    .font(.headline)
                Spacer()
                if let accessory { accessory }
            }
            content()
        }
        .padding(14)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(.separator, lineWidth: 0.5)
        )
    }
}

/// A compact labeled read-only value, e.g. a derived stat.
struct StatPill: View {
    let label: String
    let value: String
    var detail: String? = nil

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
        }
        .frame(minWidth: 64)
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator, lineWidth: 0.5))
        .help(detail ?? "")
    }
}

/// An interactive Shadowrun damage track: a row of boxes the user can fill by
/// clicking. Clicking a box sets the fill level to that box; clicking the last
/// filled box clears back one.
struct BoxTrack: View {
    let total: Int
    @Binding var filled: Int
    /// Boxes at/after these indices (1-based) start a new wound stage — drawn
    /// with a heavier divider for readability.
    var stageBoundaries: Set<Int> = []
    var tint: Color = .red

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...max(1, total), id: \.self) { box in
                Rectangle()
                    .fill(box <= filled ? tint : Color.clear)
                    .frame(width: 16, height: 16)
                    .overlay(Rectangle().strokeBorder(.secondary, lineWidth: stageBoundaries.contains(box) ? 1.5 : 0.5))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        filled = (filled == box) ? box - 1 : box
                    }
            }
        }
    }
}

/// A small "i" button that reveals an explanation in a popover — used to make
/// every choice self-explanatory without the rulebook. Renders nothing when
/// there's no message to show.
struct InfoButton: View {
    let title: String
    let message: String
    var systemImage: String = "info.circle"
    @State private var isShowing = false

    var body: some View {
        if message.isEmpty {
            EmptyView()
        } else {
            Button {
                isShowing.toggle()
            } label: {
                Image(systemName: systemImage)
                    .foregroundStyle(.secondary)
                    .imageScale(.small)
            }
            .buttonStyle(.borderless)
            .help(message)
            .popover(isPresented: $isShowing, arrowEdge: .trailing) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.headline)
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(width: 300, alignment: .leading)
            }
        }
    }
}

/// A small rounded tag, e.g. for a metatype quality or role badge.
struct TagChip: View {
    let text: String
    var systemImage: String? = nil
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 3) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text)
        }
        .font(.caption)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(tint.opacity(0.15), in: Capsule())
        .foregroundStyle(tint)
    }
}

/// Renders a list of validation issues with severity styling.
struct ValidationListView: View {
    let issues: [ValidationIssue]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(issues) { issue in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: icon(for: issue.severity))
                        .foregroundStyle(color(for: issue.severity))
                    Text(issue.message)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func icon(for severity: ValidationSeverity) -> String {
        switch severity {
        case .error:   return "xmark.octagon.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .info:    return "info.circle"
        }
    }

    private func color(for severity: ValidationSeverity) -> Color {
        switch severity {
        case .error:   return .red
        case .warning: return .orange
        case .info:    return .secondary
        }
    }
}
