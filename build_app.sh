#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
STAGE_DIR="$(mktemp -d)"
APP_BUNDLE="$STAGE_DIR/LumaSync.app"
DEST_APP="/Applications/LumaSync.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
trap 'rm -rf "$STAGE_DIR"' EXIT

echo "🔨 Building LumaSync (Release)..."
cd "$PROJECT_DIR"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/LumaSync"
if [[ ! -f "$BIN_PATH" ]]; then
    echo "❌ Binary not found at $BIN_PATH"
    exit 1
fi

echo "🎨 Generating Inverted Black-on-White Starburst AppIcon.icns..."
ICONSET_DIR="$STAGE_DIR/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" <<'SWIFT'
import AppKit
import CoreGraphics

let outDir = CommandLine.arguments[1]
let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

func renderIcon(size: Int) -> Data {
    let s = CGFloat(size)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else { fatalError() }

    // Crisp pure white macOS squircle tile (matching Vorssaint's white Dock tile)
    let inset = s * 0.085
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = s * 0.225
    let bgPath = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    // Subtle macOS icon drop shadow inside canvas
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.012), blur: s * 0.03, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.22))
    ctx.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0))
    ctx.addPath(bgPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Subtle crisp top-to-bottom white sheen
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()
    let cs = CGColorSpaceCreateDeviceRGB()
    let bgGrad = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
            CGColor(red: 0.955, green: 0.958, blue: 0.968, alpha: 1.0)
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: s), end: CGPoint(x: 0, y: 0), options: [])

    // Centered custom LumaSync vector logo (`Assets/LumaSync Logo.svg`) in bold jet black on white squircle
    let logoSize = s * 0.56
    let artMinX: CGFloat = 309.0
    let artMinY: CGFloat = 311.0
    let artSpan: CGFloat = 1382.0
    let scale = logoSize / artSpan
    let offsetX = (s - logoSize) / 2.0 - artMinX * scale
    let offsetY = (s - logoSize) / 2.0 - artMinY * scale

    // CoreGraphics origin is bottom-left, so flip Y inside artwork space
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: offsetX + x * scale, y: s - (offsetY + y * scale))
    }

    let logoPath = CGMutablePath()
    // Path 1: Top chevron/fork
    logoPath.move(to: pt(1260.69, 817.27))
    logoPath.addCurve(to: pt(748.72, 827.04), control1: pt(1120.34, 971.51), control2: pt(893.23, 974.36))
    logoPath.addLine(to: pt(494.31, 567.21))
    logoPath.addLine(to: pt(638.32, 420.68))
    logoPath.addLine(to: pt(897.23, 682.49))
    logoPath.addLine(to: pt(897.66, 311.77))
    logoPath.addLine(to: pt(1101.92, 311.70))
    logoPath.addLine(to: pt(1102.13, 682.73))
    logoPath.addLine(to: pt(1361.27, 420.45))
    logoPath.addLine(to: pt(1506.48, 567.36))
    logoPath.closeSubpath()

    // Path 2: Bottom-right arm
    logoPath.move(to: pt(1235.55, 1276.52))
    logoPath.addLine(to: pt(1329.74, 1634.48))
    logoPath.addLine(to: pt(1130.79, 1688.30))
    logoPath.addLine(to: pt(1037.14, 1333.23))
    logoPath.addCurve(to: pt(1285.00, 895.87), control1: pt(985.38, 1143.77), control2: pt(1094.67, 946.71))
    logoPath.addLine(to: pt(1637.01, 799.89))
    logoPath.addLine(to: pt(1690.36, 1000.37))
    logoPath.addLine(to: pt(1340.14, 1096.31))
    logoPath.addLine(to: pt(1470.69, 1173.54))
    logoPath.addLine(to: pt(1653.80, 1282.10))
    logoPath.addLine(to: pt(1551.18, 1462.20))
    logoPath.closeSubpath()

    // Path 3: Bottom-left arm
    logoPath.move(to: pt(717.53, 1456.48))
    logoPath.addLine(to: pt(764.01, 1276.83))
    logoPath.addLine(to: pt(448.61, 1461.99))
    logoPath.addLine(to: pt(346.23, 1282.15))
    logoPath.addLine(to: pt(659.48, 1096.72))
    logoPath.addLine(to: pt(309.64, 999.92))
    logoPath.addLine(to: pt(362.69, 799.87))
    logoPath.addLine(to: pt(720.72, 897.60))
    logoPath.addCurve(to: pt(966.59, 1316.64), control1: pt(901.82, 947.52), control2: pt(1006.52, 1134.42))
    logoPath.addLine(to: pt(868.91, 1687.79))
    logoPath.addLine(to: pt(670.03, 1633.89))
    logoPath.closeSubpath()

    ctx.setFillColor(CGColor(red: 0.055, green: 0.06, blue: 0.075, alpha: 1.0))
    ctx.addPath(logoPath)
    ctx.fillPath()
    ctx.restoreGState()

    // Crisp hairline border on white squircle
    ctx.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.09))
    ctx.setLineWidth(max(1, s * 0.008))
    ctx.addPath(bgPath)
    ctx.strokePath()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for (sz, name) in sizes {
    let data = renderIcon(size: sz)
    let url = URL(fileURLWithPath: outDir).appendingPathComponent(name)
    try! data.write(to: url)
}
SWIFT

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/LumaSync"
cp "$PROJECT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

echo "🔏 Signing LumaSync.app (stable bundle identifier requirement)..."
codesign --force --deep --sign - -r='designated => identifier "com.lumasync.app"' "$APP_BUNDLE"

echo "📦 Installing to $DEST_APP (no duplicate copies left behind)..."
killall LumaSync 2>/dev/null || true
rm -rf "$DEST_APP" "$PROJECT_DIR/build"
cp -R "$APP_BUNDLE" "$DEST_APP"
codesign --verify --deep --strict "$DEST_APP"
touch "$DEST_APP"

echo "✅ Installed: $DEST_APP"
