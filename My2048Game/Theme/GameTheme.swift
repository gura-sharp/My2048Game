import SwiftUI

enum GameSkin: String, CaseIterable, Identifiable {
    case classic
    case neon

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .classic:
            "Classic"
        case .neon:
            "Neon"
        }
    }
}

enum GameTheme {
    static let neonPink = Color(red: 1.00, green: 0.22, blue: 0.72)
    static let neonCyan = Color(red: 0.11, green: 0.86, blue: 1.00)
    static let neonPurple = Color(red: 0.61, green: 0.25, blue: 1.00)

    static func background(for skin: GameSkin) -> LinearGradient {
        switch skin {
        case .classic:
            LinearGradient(
                colors: [
                    Color(red: 0.98, green: 0.97, blue: 0.93),
                    Color(red: 0.96, green: 0.94, blue: 0.88)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .neon:
            LinearGradient(
                colors: [
                    Color(red: 0.01, green: 0.02, blue: 0.06),
                    Color(red: 0.03, green: 0.04, blue: 0.12),
                    Color(red: 0.00, green: 0.01, blue: 0.04)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    static func titleGradient(for skin: GameSkin) -> LinearGradient {
        switch skin {
        case .classic:
            LinearGradient(colors: [ink(for: skin), ink(for: skin)], startPoint: .leading, endPoint: .trailing)
        case .neon:
            LinearGradient(colors: [neonPink, Color.white, neonCyan], startPoint: .leading, endPoint: .trailing)
        }
    }

    static func surface(for skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            Color(red: 0.99, green: 0.98, blue: 0.94)
        case .neon:
            Color(red: 0.04, green: 0.05, blue: 0.12).opacity(0.88)
        }
    }

    static func surfaceRaised(for skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            Color(red: 0.92, green: 0.88, blue: 0.80)
        case .neon:
            Color(red: 0.08, green: 0.09, blue: 0.18).opacity(0.92)
        }
    }

    static func ink(for skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            Color(red: 0.47, green: 0.43, blue: 0.39)
        case .neon:
            Color(red: 0.94, green: 0.97, blue: 1.00)
        }
    }

    static func mutedInk(for skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            Color(red: 0.55, green: 0.50, blue: 0.45)
        case .neon:
            Color(red: 0.55, green: 0.68, blue: 0.78)
        }
    }

    static func primaryAction(for skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            Color(red: 0.56, green: 0.47, blue: 0.39)
        case .neon:
            neonCyan
        }
    }

    static func secondaryAction(for skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            Color(red: 0.47, green: 0.43, blue: 0.39)
        case .neon:
            neonPink
        }
    }

    static func achievement(for skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            Color(red: 0.93, green: 0.68, blue: 0.14)
        case .neon:
            neonPink
        }
    }

    static func danger(for skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            Color(red: 0.84, green: 0.24, blue: 0.30)
        case .neon:
            Color(red: 1.00, green: 0.25, blue: 0.38)
        }
    }

    static func board(for skin: GameSkin) -> LinearGradient {
        switch skin {
        case .classic:
            LinearGradient(
                colors: [Color(red: 0.73, green: 0.68, blue: 0.63), Color(red: 0.66, green: 0.60, blue: 0.55)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .neon:
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.08, blue: 0.15), Color(red: 0.02, green: 0.04, blue: 0.10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    static func boardStroke(for skin: GameSkin) -> LinearGradient {
        switch skin {
        case .classic:
            LinearGradient(
                colors: [Color.black.opacity(0.10), Color.black.opacity(0.06)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .neon:
            LinearGradient(colors: [neonPink, neonPurple, neonCyan], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    static func emptyTile(for skin: GameSkin) -> LinearGradient {
        switch skin {
        case .classic:
            LinearGradient(
                colors: [Color(red: 0.80, green: 0.76, blue: 0.70), Color(red: 0.77, green: 0.72, blue: 0.66)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .neon:
            LinearGradient(
                colors: [Color(red: 0.12, green: 0.13, blue: 0.21), Color(red: 0.06, green: 0.08, blue: 0.14)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    static func scoreCard(for skin: GameSkin) -> LinearGradient {
        switch skin {
        case .classic:
            LinearGradient(
                colors: [Color(red: 0.73, green: 0.68, blue: 0.63), Color(red: 0.63, green: 0.57, blue: 0.51)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .neon:
            LinearGradient(
                colors: [
                    Color(red: 0.07, green: 0.09, blue: 0.18).opacity(0.96),
                    Color(red: 0.02, green: 0.03, blue: 0.08).opacity(0.96)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    static func tileBackground(for value: Int, skin: GameSkin) -> LinearGradient {
        let colors: [Color]

        switch skin {
        case .classic:
            switch value {
            case 2:
                colors = [Color(red: 0.93, green: 0.89, blue: 0.81), Color(red: 0.90, green: 0.85, blue: 0.76)]
            case 4:
                colors = [Color(red: 0.93, green: 0.88, blue: 0.78), Color(red: 0.90, green: 0.83, blue: 0.71)]
            case 8:
                colors = [Color(red: 0.95, green: 0.69, blue: 0.47), Color(red: 0.91, green: 0.59, blue: 0.36)]
            case 16:
                colors = [Color(red: 0.96, green: 0.58, blue: 0.39), Color(red: 0.92, green: 0.48, blue: 0.29)]
            case 32:
                colors = [Color(red: 0.96, green: 0.49, blue: 0.37), Color(red: 0.90, green: 0.38, blue: 0.31)]
            case 64:
                colors = [Color(red: 0.96, green: 0.37, blue: 0.23), Color(red: 0.88, green: 0.28, blue: 0.18)]
            case 128:
                colors = [Color(red: 0.93, green: 0.81, blue: 0.45), Color(red: 0.88, green: 0.72, blue: 0.34)]
            case 256:
                colors = [Color(red: 0.93, green: 0.80, blue: 0.38), Color(red: 0.88, green: 0.70, blue: 0.28)]
            case 512:
                colors = [Color(red: 0.93, green: 0.78, blue: 0.31), Color(red: 0.88, green: 0.68, blue: 0.23)]
            case 1024:
                colors = [Color(red: 0.93, green: 0.76, blue: 0.24), Color(red: 0.88, green: 0.66, blue: 0.18)]
            case 2048:
                colors = [Color(red: 0.93, green: 0.75, blue: 0.17), Color(red: 0.86, green: 0.61, blue: 0.12)]
            default:
                colors = [Color(red: 0.24, green: 0.22, blue: 0.20), Color(red: 0.18, green: 0.16, blue: 0.15)]
            }
        case .neon:
            switch value {
            case 2:
                colors = [Color(red: 0.24, green: 0.25, blue: 0.34), Color(red: 0.12, green: 0.14, blue: 0.22)]
            case 4:
                colors = [Color(red: 0.27, green: 0.25, blue: 0.34), Color(red: 0.13, green: 0.13, blue: 0.21)]
            case 8:
                colors = [Color(red: 0.13, green: 0.28, blue: 0.38), Color(red: 0.08, green: 0.15, blue: 0.25)]
            case 16:
                colors = [Color(red: 0.10, green: 0.32, blue: 0.58), Color(red: 0.11, green: 0.12, blue: 0.34)]
            case 32:
                colors = [Color(red: 0.96, green: 0.18, blue: 0.58), Color(red: 0.41, green: 0.06, blue: 0.26)]
            case 64:
                colors = [Color(red: 0.16, green: 0.38, blue: 1.00), Color(red: 0.10, green: 0.07, blue: 0.50)]
            case 128:
                colors = [Color(red: 1.00, green: 0.20, blue: 0.60), Color(red: 0.56, green: 0.05, blue: 0.34)]
            case 256:
                colors = [Color(red: 0.68, green: 0.22, blue: 1.00), Color(red: 0.18, green: 0.14, blue: 0.68)]
            case 512:
                colors = [Color(red: 0.19, green: 0.82, blue: 1.00), Color(red: 0.06, green: 0.34, blue: 0.58)]
            case 1024:
                colors = [Color(red: 0.90, green: 0.30, blue: 1.00), Color(red: 0.13, green: 0.36, blue: 0.80)]
            case 2048:
                colors = [Color(red: 0.10, green: 0.85, blue: 1.00), Color(red: 0.05, green: 0.42, blue: 0.62)]
            default:
                colors = [Color(red: 0.16, green: 0.17, blue: 0.25), Color(red: 0.08, green: 0.09, blue: 0.16)]
            }
        }

        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static func tileForeground(for value: Int, skin: GameSkin) -> Color {
        switch skin {
        case .classic:
            value <= 4 ? ink(for: skin) : .white
        case .neon:
            value <= 16 ? Color(red: 0.91, green: 0.94, blue: 1.00) : .white
        }
    }

    static func tileGlow(for value: Int, skin: GameSkin) -> Color {
        guard skin == .neon else {
            return .clear
        }

        switch value {
        case 32, 128:
            return neonPink
        case 64, 256, 1024:
            return neonPurple
        case 512, 2048:
            return neonCyan
        case 16:
            return Color(red: 0.20, green: 0.52, blue: 1.00)
        default:
            return Color.white.opacity(0.28)
        }
    }

    static func isNeon(_ skin: GameSkin) -> Bool {
        skin == .neon
    }
}
