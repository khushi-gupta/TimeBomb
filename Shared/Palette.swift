import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let ink = Color(hex: 0x17110C)
    static let cream = Color(hex: 0xFFF8EE)
    static let paper = Color(hex: 0xF3E6C8)
    static let safe = Color(hex: 0x9CC9E0)
    static let fire = Color(hex: 0xF5493A)
}

extension Stage {
    var color: Color {
        switch self {
        case .lit: Color(hex: 0xCDBB7A)
        case .ticking: Color(hex: 0xF5B41A)
        case .hot: Color(hex: 0xFA7F22)
        case .critical: Color(hex: 0xF5493A)
        }
    }
}

extension Font {
    /// The tall condensed face used for every number and heading.
    static func digits(_ size: CGFloat) -> Font {
        .system(size: size, weight: .heavy).width(.condensed).monospacedDigit()
    }
}

struct Bar: View {
    var value: Double
    var track = Color.ink.opacity(0.2)
    var fill = Color.ink
    var height: CGFloat = 6
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(fill).frame(width: value <= 0 ? 0 : max(height, g.size.width * min(1, value)))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
