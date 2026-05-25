import SwiftUI

enum GameFonts {
    static func title(size: CGFloat, skin: GameSkin) -> Font {
        switch skin {
        case .classic:
            return .system(size: size, weight: .black, design: .rounded)
        case .neon:
            return .custom("OxaniumRoman-ExtraBold", size: size)
        case .overclock:
            return .custom("Orbitron-Black", size: size)
        }
    }

    static func tile(size: CGFloat, skin: GameSkin) -> Font {
        switch skin {
        case .classic:
            return .system(size: size, weight: .black, design: .rounded)
        case .neon:
            return .custom("OxaniumRoman-ExtraBold", size: size)
        case .overclock:
            return .custom("Orbitron-Black", size: size)
        }
    }

    static func text(size: CGFloat, weight: Font.Weight, skin: GameSkin) -> Font {
        switch skin {
        case .classic:
            return .system(size: size, weight: weight, design: .rounded)
        case .neon:
            return .custom(oxaniumFontName(for: weight), size: size)
        case .overclock:
            return .custom(orbitronFontName(for: weight), size: size)
        }
    }

    private static func oxaniumFontName(for weight: Font.Weight) -> String {
        switch weight {
        case .black, .heavy:
            "OxaniumRoman-ExtraBold"
        case .bold:
            "OxaniumRoman-Bold"
        case .semibold:
            "OxaniumRoman-SemiBold"
        case .medium:
            "OxaniumRoman-Medium"
        default:
            "OxaniumRoman-Regular"
        }
    }

    private static func orbitronFontName(for weight: Font.Weight) -> String {
        switch weight {
        case .black, .heavy:
            "Orbitron-Black"
        case .bold:
            "Orbitron-Bold"
        case .semibold:
            "Orbitron-SemiBold"
        case .medium:
            "Orbitron-Medium"
        default:
            "Orbitron-Regular"
        }
    }
}
