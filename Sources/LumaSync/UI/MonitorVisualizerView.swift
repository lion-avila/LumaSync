import SwiftUI

/// Balanced widescreen miniature monitor silhouette surrounded by the live 65-LED ambient glow halo.
public struct MonitorVisualizerView: View {
    let leds: [RGBColor]
    let layout: StripLayoutConfig
    let isPowerOn: Bool
    let statusLabel: String

    private var edgeColors: (left: [Color], top: [Color], right: [Color], bottom: [Color]) {
        guard isPowerOn, !leds.isEmpty else {
            return ([.clear], [.clear], [.clear], [.clear])
        }
        let breakdown = layout.edgeBreakdown()
        let ordered: [RGBColor]
        switch layout.direction {
        case .clockwise:
            ordered = leds
        case .counterClockwise:
            let rSlice = Array(leds.prefix(breakdown.right)).reversed()
            let tStart = min(leds.count, breakdown.right)
            let tEnd = min(leds.count, tStart + breakdown.top)
            let tSlice = Array(leds[tStart..<tEnd]).reversed()
            let lStart = tEnd
            let lEnd = min(leds.count, lStart + breakdown.left)
            let lSlice = Array(leds[lStart..<lEnd]).reversed()
            let bStart = lEnd
            let bSlice = bStart < leds.count ? Array(leds[bStart...]).reversed() : []
            ordered = Array(lSlice) + Array(tSlice) + Array(rSlice) + Array(bSlice)
        }

        func slice(_ start: Int, _ count: Int) -> [Color] {
            guard count > 0, start < ordered.count else { return [] }
            let end = min(ordered.count, start + count)
            return ordered[start..<end].map { $0.swiftUIColor }
        }

        return (
            slice(0, breakdown.left),
            slice(breakdown.left, breakdown.top),
            slice(breakdown.left + breakdown.top, breakdown.right),
            slice(breakdown.left + breakdown.top + breakdown.right, breakdown.bottom)
        )
    }

    public var body: some View {
        let edges = edgeColors
        // Exact 16:9 widescreen monitor aspect ratio (144 × 81) — zero stretching!
        let monW: CGFloat = 144
        let monH: CGFloat = 81

        ZStack {
            if isPowerOn {
                ZStack {
                    if !edges.top.isEmpty {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(LinearGradient(colors: edges.top, startPoint: .leading, endPoint: .trailing))
                            .frame(width: monW + 8, height: 14)
                            .offset(y: -(monH / 2 + 4))
                            .blur(radius: 14)
                            .opacity(0.88)
                    }
                    if !edges.left.isEmpty {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(LinearGradient(colors: edges.left.reversed(), startPoint: .top, endPoint: .bottom))
                            .frame(width: 16, height: monH + 4)
                            .offset(x: -(monW / 2 + 5), y: -2)
                            .blur(radius: 14)
                            .opacity(0.88)
                    }
                    if !edges.right.isEmpty {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(LinearGradient(colors: edges.right, startPoint: .top, endPoint: .bottom))
                            .frame(width: 16, height: monH + 4)
                            .offset(x: (monW / 2 + 5), y: -2)
                            .blur(radius: 14)
                            .opacity(0.88)
                    }
                }
            }

            VStack(spacing: 0) {
                ZStack {
                    if isPowerOn {
                        if !edges.top.isEmpty {
                            Capsule()
                                .fill(LinearGradient(colors: edges.top, startPoint: .leading, endPoint: .trailing))
                                .frame(width: monW, height: 2.5)
                                .offset(y: -(monH / 2 + 2.5))
                        }
                        if !edges.left.isEmpty {
                            Capsule()
                                .fill(LinearGradient(colors: edges.left.reversed(), startPoint: .top, endPoint: .bottom))
                                .frame(width: 2.5, height: monH)
                                .offset(x: -(monW / 2 + 3), y: 0)
                        }
                        if !edges.right.isEmpty {
                            Capsule()
                                .fill(LinearGradient(colors: edges.right, startPoint: .top, endPoint: .bottom))
                                .frame(width: 2.5, height: monH)
                                .offset(x: (monW / 2 + 3), y: 0)
                        }
                    }

                    RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 0.14), Color(white: 0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: monW, height: monH)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75)
                        )
                        .overlay {
                            Text(statusLabel)
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(isPowerOn ? 0.90 : 0.42))
                                .lineLimit(1)
                                .padding(.horizontal, 10)
                        }
                }

                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 14, height: 6)
                Capsule()
                    .fill(Color.white.opacity(0.22))
                    .frame(width: 44, height: 2.5)
            }
            .offset(y: 3)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 110)
        .drawingGroup()
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.black.opacity(0.26))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.75)
        )
        .clipped()
    }
}
