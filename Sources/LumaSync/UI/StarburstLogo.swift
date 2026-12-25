import SwiftUI
import AppKit

/// Exact vector geometry of the user's custom LumaSync Logo (`Assets/LumaSync Logo.svg`, 2000×2000).
public struct StarburstShape: Shape {
    public init() {}

    public func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        // Original artwork spans roughly x: 310..1690, y: 312..1688 inside 2000×2000
        // Scale tightly so the emblem fills `rect` cleanly with balanced visual weight
        let artMinX: CGFloat = 309.0
        let artMinY: CGFloat = 311.0
        let artSpan: CGFloat = 1382.0
        let scale = size / artSpan
        let offsetX = rect.midX - (artSpan * scale) / 2.0 - artMinX * scale
        let offsetY = rect.midY - (artSpan * scale) / 2.0 - artMinY * scale

        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: offsetX + x * scale, y: offsetY + y * scale)
        }

        var path = Path()

        // Path 1: Top chevron/fork
        path.move(to: pt(1260.69, 817.27))
        path.addCurve(to: pt(748.72, 827.04), control1: pt(1120.34, 971.51), control2: pt(893.23, 974.36))
        path.addLine(to: pt(494.31, 567.21))
        path.addLine(to: pt(638.32, 420.68))
        path.addLine(to: pt(897.23, 682.49))
        path.addLine(to: pt(897.66, 311.77))
        path.addLine(to: pt(1101.92, 311.70))
        path.addLine(to: pt(1102.13, 682.73))
        path.addLine(to: pt(1361.27, 420.45))
        path.addLine(to: pt(1506.48, 567.36))
        path.closeSubpath()

        // Path 2: Bottom-right arm
        path.move(to: pt(1235.55, 1276.52))
        path.addLine(to: pt(1329.74, 1634.48))
        path.addLine(to: pt(1130.79, 1688.30))
        path.addLine(to: pt(1037.14, 1333.23))
        path.addCurve(to: pt(1285.00, 895.87), control1: pt(985.38, 1143.77), control2: pt(1094.67, 946.71))
        path.addLine(to: pt(1637.01, 799.89))
        path.addLine(to: pt(1690.36, 1000.37))
        path.addLine(to: pt(1340.14, 1096.31))
        path.addLine(to: pt(1470.69, 1173.54))
        path.addLine(to: pt(1653.80, 1282.10))
        path.addLine(to: pt(1551.18, 1462.20))
        path.closeSubpath()

        // Path 3: Bottom-left arm
        path.move(to: pt(717.53, 1456.48))
        path.addLine(to: pt(764.01, 1276.83))
        path.addLine(to: pt(448.61, 1461.99))
        path.addLine(to: pt(346.23, 1282.15))
        path.addLine(to: pt(659.48, 1096.72))
        path.addLine(to: pt(309.64, 999.92))
        path.addLine(to: pt(362.69, 799.87))
        path.addLine(to: pt(720.72, 897.60))
        path.addCurve(to: pt(966.59, 1316.64), control1: pt(901.82, 947.52), control2: pt(1006.52, 1134.42))
        path.addLine(to: pt(868.91, 1687.79))
        path.addLine(to: pt(670.03, 1633.89))
        path.closeSubpath()

        return path
    }
}

/// Pure floating LumaSync emblem (no square tile — crisp white in Dark Mode, jet black in Light Mode).
public struct LumaSyncLogoBadge: View {
    public var size: CGFloat = 28

    public init(size: CGFloat = 28) {
        self.size = size
    }

    public var body: some View {
        StarburstShape()
            .fill(Color.primary)
            .frame(width: size, height: size)
    }
}

/// Renders the exact custom LumaSync emblem as a crisp monochrome macOS menu bar template NSImage.
public enum MenuBarLogoRenderer {
    public static func makeTemplateImage(dimmed: Bool = false) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: true) { rect in
            let insetRect = rect.insetBy(dx: 1.4, dy: 1.4)
            let path = StarburstShape().path(in: insetRect)
            let color = dimmed ? NSColor.black.withAlphaComponent(0.45) : NSColor.black
            color.setFill()
            if let ctx = NSGraphicsContext.current?.cgContext {
                ctx.addPath(path.cgPath)
                ctx.fillPath()
            }
            return true
        }
        img.isTemplate = true
        return img
    }
}
