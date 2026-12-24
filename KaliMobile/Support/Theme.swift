import SwiftUI
import UIKit

/// Central palette and reusable styling for the Kali Linux Mobile interface.
enum KaliTheme {
    static let background = Color(hex: 0x05070B)
    static let backgroundElevated = Color(hex: 0x090E17)
    static let surface = Color(hex: 0x0D141F)
    static let surfaceHigh = Color(hex: 0x131D2C)
    static let surfaceLighter = Color(hex: 0x1A2638)
    static let border = Color.white.opacity(0.08)
    static let borderBright = Color(hex: 0x2BA6FF).opacity(0.45)

    static let accent = Color(hex: 0x2BA6FF)
    static let accentBright = Color(hex: 0x6FD0FF)
    static let accentDeep = Color(hex: 0x0F6FE8)
    static let cyan = Color(hex: 0x5CE1E6)
    static let violet = Color(hex: 0x9D7CFF)
    static let success = Color(hex: 0x32E08B)
    static let warning = Color(hex: 0xFFB224)
    static let danger = Color(hex: 0xFF5D6C)
    static let pink = Color(hex: 0xFF6FB5)

    static let textPrimary = Color(hex: 0xECF3FF)
    static let textSecondary = Color(hex: 0x97A9C2)
    static let textTertiary = Color(hex: 0x61738D)
    static let consoleBackground = Color(hex: 0x070B11)

    static let accentGradient = LinearGradient(
        colors: [Color(hex: 0x1B8DFF), Color(hex: 0x5CE1E6)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let heroGradient = LinearGradient(
        colors: [Color(hex: 0x102B4D), Color(hex: 0x0A1322), Color(hex: 0x070B12)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255.0
        let green = CGFloat((hex >> 8) & 0xFF) / 255.0
        let blue = CGFloat(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }
}

/// Full-screen backdrop with soft ambient glows.
struct KaliBackground: View {
    var body: some View {
        ZStack {
            KaliTheme.background
            Circle()
                .fill(KaliTheme.accent.opacity(0.20))
                .frame(width: 360, height: 360)
                .blur(radius: 110)
                .offset(x: 150, y: -330)
            Circle()
                .fill(KaliTheme.violet.opacity(0.13))
                .frame(width: 320, height: 320)
                .blur(radius: 120)
                .offset(x: -160, y: 380)
            LinearGradient(
                colors: [Color.white.opacity(0.035), .clear, Color.black.opacity(0.25)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .ignoresSafeArea()
    }
}

struct CardBackground: ViewModifier {
    var padding: CGFloat
    var cornerRadius: CGFloat
    var glow: Bool

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(KaliTheme.surface.opacity(0.94))
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .stroke(
                                glow ? KaliTheme.borderBright : KaliTheme.border,
                                lineWidth: 1
                            )
                    )
                    .shadow(color: glow ? KaliTheme.accent.opacity(0.16) : .clear, radius: 18, y: 6)
            )
    }
}

extension View {
    func kaliCard(padding: CGFloat = 16, cornerRadius: CGFloat = 20, glow: Bool = false) -> some View {
        modifier(CardBackground(padding: padding, cornerRadius: cornerRadius, glow: glow))
    }
}

/// Compact capsule used for statuses and labels.
struct KaliPill: View {
    let text: String
    var icon: String?
    var color: Color = KaliTheme.accent

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(color.opacity(0.13), in: Capsule())
        .overlay(Capsule().stroke(color.opacity(0.28), lineWidth: 1))
    }
}

/// Section header with optional trailing accessory.
struct SectionHeader<Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var trailing: () -> Trailing

    init(_ title: String, subtitle: String? = nil, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(KaliTheme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(KaliTheme.textSecondary)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(_ title: String, subtitle: String? = nil) {
        self.init(title, subtitle: subtitle) { EmptyView() }
    }
}

/// A small progress bar with a tinted fill.
struct KaliProgressBar: View {
    let value: Double
    var tint: Color = KaliTheme.accent

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule()
                    .fill(LinearGradient(colors: [tint.opacity(0.75), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(4, proxy.size.width * CGFloat(min(max(value, 0), 1))))
            }
        }
        .frame(height: 6)
    }
}

/// Reusable primary action button.
struct KaliPrimaryButtonStyle: ButtonStyle {
    var tint: Color = KaliTheme.accent

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(Color(hex: 0x04111F))
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .background(
                LinearGradient(
                    colors: [tint, tint.opacity(0.78)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.8 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct KaliSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(KaliTheme.textPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(KaliTheme.surfaceHigh, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(KaliTheme.border, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

/// The original Kali Linux Mobile mark: a prompt inside a glowing hexagon.
struct KaliMark: View {
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x12335A), Color(hex: 0x07101E)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            HexagonShape()
                .stroke(KaliTheme.accentGradient, lineWidth: max(1.5, size * 0.045))
                .padding(size * 0.13)
                .shadow(color: KaliTheme.accent.opacity(0.65), radius: size * 0.10)
            Text(">_")
                .font(.system(size: size * 0.34, weight: .heavy, design: .monospaced))
                .foregroundStyle(KaliTheme.textPrimary)
                .shadow(color: KaliTheme.accent.opacity(0.7), radius: size * 0.08)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct HexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        for index in 0..<6 {
            let angle = Angle.degrees(Double(index) * 60.0 - 90.0).radians
            let point = CGPoint(
                x: center.x + CGFloat(cos(angle)) * radius,
                y: center.y + CGFloat(sin(angle)) * radius
            )
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.closeSubpath()
        return path
    }
}
