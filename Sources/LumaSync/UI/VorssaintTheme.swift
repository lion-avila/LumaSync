import SwiftUI
import AppKit

/// Native macOS translucent frosted glass backdrop (Vorssaint / Control Center style).
public struct VisualEffectBackground: NSViewRepresentable {
    public var material: NSVisualEffectView.Material
    public var blendingMode: NSVisualEffectView.BlendingMode

    public init(
        material: NSVisualEffectView.Material = .hudWindow,
        blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    ) {
        self.material = material
        self.blendingMode = blendingMode
    }

    public func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = true
        return view
    }

    public func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

/// Vorssaint-style popover silhouette with a smooth top caret/arrow pointing up to the menu bar icon.
public struct PopoverBubbleShape: InsettableShape {
    public var cornerRadius: CGFloat = 16
    public var arrowWidth: CGFloat = 24
    public var arrowHeight: CGFloat = 10
    public var arrowOffset: CGFloat = 0 // Horizontal offset from center
    public var insetAmount: CGFloat = 0

    public func inset(by amount: CGFloat) -> PopoverBubbleShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    public func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let cr = max(4, cornerRadius - insetAmount)
        let topY = r.minY + arrowHeight
        let clampedOffset = min(r.width / 2 - cr - arrowWidth / 2 - 4,
                                max(-(r.width / 2 - cr - arrowWidth / 2 - 4), arrowOffset))
        let arrowCenterX = r.midX + clampedOffset
        let arrowLeftX = arrowCenterX - arrowWidth / 2
        let arrowRightX = arrowCenterX + arrowWidth / 2

        var p = Path()
        // Start on top edge to the right of top-left corner
        p.move(to: CGPoint(x: r.minX + cr, y: topY))

        // Smooth curved caret arrow pointing up (matches macOS / Vorssaint popover notch)
        p.addLine(to: CGPoint(x: arrowLeftX, y: topY))
        p.addCurve(
            to: CGPoint(x: arrowCenterX, y: r.minY),
            control1: CGPoint(x: arrowLeftX + arrowWidth * 0.25, y: topY),
            control2: CGPoint(x: arrowCenterX - arrowWidth * 0.16, y: r.minY)
        )
        p.addCurve(
            to: CGPoint(x: arrowRightX, y: topY),
            control1: CGPoint(x: arrowCenterX + arrowWidth * 0.16, y: r.minY),
            control2: CGPoint(x: arrowRightX - arrowWidth * 0.25, y: topY)
        )

        // Top-right corner
        p.addLine(to: CGPoint(x: r.maxX - cr, y: topY))
        p.addArc(center: CGPoint(x: r.maxX - cr, y: topY + cr), radius: cr, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)

        // Right edge & bottom-right corner
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - cr))
        p.addArc(center: CGPoint(x: r.maxX - cr, y: r.maxY - cr), radius: cr, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)

        // Bottom edge & bottom-left corner
        p.addLine(to: CGPoint(x: r.minX + cr, y: r.maxY))
        p.addArc(center: CGPoint(x: r.minX + cr, y: r.maxY - cr), radius: cr, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)

        // Left edge & top-left corner
        p.addLine(to: CGPoint(x: r.minX, y: topY + cr))
        p.addArc(center: CGPoint(x: r.minX + cr, y: topY + cr), radius: cr, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}

/// Subtle native macOS hover highlight modifier for chips, tiles, and footer buttons.
public struct HoverPillModifier: ViewModifier {
    var cornerRadius: CGFloat = 8
    @State private var isHovered = false

    public func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.primary.opacity(isHovered ? 0.07 : 0.0))
                    .allowsHitTesting(false)
            )
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

public extension View {
    func vorssaintHover(cornerRadius: CGFloat = 8) -> some View {
        modifier(HoverPillModifier(cornerRadius: cornerRadius))
    }
}

/// Native AppKit mouse-tracking surface (`acceptsFirstMouse = true`) so sliders and 2D color pads
/// respond on the VERY FIRST click and drag smoothly at 120Hz.
public struct InteractiveDragOverlay: NSViewRepresentable {
    public var onUpdate: (_ normX: Double, _ normY: Double, _ isDragging: Bool) -> Void

    public init(onUpdate: @escaping (_ normX: Double, _ normY: Double, _ isDragging: Bool) -> Void) {
        self.onUpdate = onUpdate
    }

    public func makeNSView(context: Context) -> DragTrackingNSView {
        let view = DragTrackingNSView()
        view.onUpdate = onUpdate
        return view
    }

    public func updateNSView(_ nsView: DragTrackingNSView, context: Context) {
        nsView.onUpdate = onUpdate
    }

    public final class DragTrackingNSView: NSView {
        var onUpdate: ((Double, Double, Bool) -> Void)?

        public override var isFlipped: Bool { true }
        public override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        public override var mouseDownCanMoveWindow: Bool { false }

        public override func mouseDown(with event: NSEvent) {
            emit(event: event, dragging: true)
        }

        public override func mouseDragged(with event: NSEvent) {
            emit(event: event, dragging: true)
        }

        public override func mouseUp(with event: NSEvent) {
            emit(event: event, dragging: false)
        }

        private func emit(event: NSEvent, dragging: Bool) {
            let pt = convert(event.locationInWindow, from: nil)
            let w = max(1, bounds.width)
            let h = max(1, bounds.height)
            let nx = min(1.0, max(0.0, Double(pt.x / w)))
            let ny = min(1.0, max(0.0, Double(pt.y / h)))
            onUpdate?(nx, ny, dragging)
        }
    }
}

/// Vorssaint-grade smoked Liquid Glass backdrop:
/// Stays rich, deep, and 100% legible even over bright white webpages while preserving
/// smooth behind-window translucency and specular glass depth.
public struct LiquidGlassBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    public var useLiquidGlass: Bool

    public init(useLiquidGlass: Bool) {
        self.useLiquidGlass = useLiquidGlass
    }

    public var body: some View {
        ZStack {
            if useLiquidGlass {
                VisualEffectBackground(
                    material: .popover,
                    blendingMode: .behindWindow
                )
                // Adaptive smoked tint so white/black text ALWAYS has Vorssaint-level contrast
                // even when floating over pure white Safari/Chrome pages!
                if colorScheme == .dark {
                    LinearGradient(
                        colors: [
                            Color(red: 0.11, green: 0.115, blue: 0.13).opacity(0.74),
                            Color(red: 0.08, green: 0.085, blue: 0.10).opacity(0.80)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                } else {
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.78),
                            Color(white: 0.95).opacity(0.82)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            } else {
                if colorScheme == .dark {
                    Color(red: 0.13, green: 0.135, blue: 0.15)
                } else {
                    Color(white: 0.965)
                }
            }
        }
    }
}

/// Vorssaint-inspired modular glass card container with crisp adaptive contrast.
public struct GlassCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    public var padding: CGFloat = 11
    @ViewBuilder public let content: () -> Content

    public init(padding: CGFloat = 11, @ViewBuilder content: @escaping () -> Content) {
        self.padding = padding
        self.content = content
    }

    public var body: some View {
        content()
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.068) : Color.black.opacity(0.045))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.08), lineWidth: 0.75)
            )
    }
}

/// Vorssaint-style tactile horizontal capsule slider powered by native AppKit mouse tracking.
public struct CapsuleSlider: View {
    let title: String
    let icon: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var tint: Color = .accentColor
    var gradient: LinearGradient? = nil
    var compact: Bool = false
    var valueFormatter: (Double) -> String = { "\(Int(round($0 * 100)))%" }
    var onChanged: ((Double) -> Void)? = nil

    @State private var isDragging = false

    private var normalized: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(1, max(0, (value - range.lowerBound) / span))
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 5) {
            if !title.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 13)
                    Text(title)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.9))
                    Spacer()
                    Text(valueFormatter(value))
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let trackH = geo.size.height
                let fillWidth = max(trackH, width * normalized)

                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(0.09))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.75)
                        )

                    if let gradient {
                        Capsule(style: .continuous)
                            .fill(gradient)
                            .opacity(0.88)
                        Circle()
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                            .frame(width: trackH - 5, height: trackH - 5)
                            .offset(x: min(width - trackH + 3, max(2.5, width * normalized - (trackH - 5) / 2)))
                    } else {
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [tint.opacity(0.76), tint],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: fillWidth)

                        Circle()
                            .fill(Color.white.opacity(isDragging ? 1.0 : 0.92))
                            .shadow(color: .black.opacity(0.22), radius: 1.5, y: 0.5)
                            .frame(width: trackH - 7, height: trackH - 7)
                            .offset(x: max(3.5, fillWidth - (trackH - 3.5)))
                    }

                    InteractiveDragOverlay { nx, _, dragging in
                        isDragging = dragging
                        let newVal = range.lowerBound + nx * (range.upperBound - range.lowerBound)
                        value = newVal
                        onChanged?(newVal)
                    }
                }
            }
            .frame(height: compact ? 18 : 21)
        }
    }
}

/// Compact Vorssaint-style uppercase section header label with locked height (zero tab-switch jitter).
public struct SectionLabel: View {
    let text: String
    var trailing: String? = nil

    public var body: some View {
        HStack {
            Text(text.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(0.8)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .frame(height: 14)
    }
}

/// Shared pixel-locked header toggle row used across all 4 mode tabs (Color, Sync, Audio, Effects)
/// so the title, subtitle, and macOS Toggle switch never shift by even 1px when switching tabs.
public struct ModeHeaderRow: View {
    let title: String
    let subtitle: String
    @Binding var isOn: Bool

    public var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 10, weight: .regular))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .frame(height: 32)
    }
}
