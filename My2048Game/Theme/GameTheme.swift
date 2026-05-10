import SwiftUI

enum GameTheme {
    static let background = Color(red: 0.98, green: 0.97, blue: 0.93)
    static let surface = Color(red: 0.99, green: 0.98, blue: 0.94)
    static let ink = Color(red: 0.47, green: 0.43, blue: 0.39)
    static let mutedInk = Color(red: 0.55, green: 0.50, blue: 0.45)
    static let board = Color(red: 0.73, green: 0.68, blue: 0.63)
    static let emptyTile = Color(red: 0.80, green: 0.76, blue: 0.70)
    static let scoreCard = Color(red: 0.73, green: 0.68, blue: 0.63)
    static let primaryAction = Color(red: 0.56, green: 0.47, blue: 0.39)
    static let secondaryAction = Color(red: 0.47, green: 0.43, blue: 0.39)
    static let achievement = Color(red: 0.93, green: 0.68, blue: 0.14)

    static func tileBackground(for value: Int) -> Color {
        switch value {
        case 2:
            Color(red: 0.93, green: 0.89, blue: 0.81)
        case 4:
            Color(red: 0.93, green: 0.88, blue: 0.78)
        case 8:
            Color(red: 0.95, green: 0.69, blue: 0.47)
        case 16:
            Color(red: 0.96, green: 0.58, blue: 0.39)
        case 32:
            Color(red: 0.96, green: 0.49, blue: 0.37)
        case 64:
            Color(red: 0.96, green: 0.37, blue: 0.23)
        case 128:
            Color(red: 0.93, green: 0.81, blue: 0.45)
        case 256:
            Color(red: 0.93, green: 0.80, blue: 0.38)
        case 512:
            Color(red: 0.93, green: 0.78, blue: 0.31)
        case 1024:
            Color(red: 0.93, green: 0.76, blue: 0.24)
        case 2048:
            Color(red: 0.93, green: 0.75, blue: 0.17)
        default:
            Color(red: 0.24, green: 0.22, blue: 0.20)
        }
    }

    static func tileForeground(for value: Int) -> Color {
        value <= 4 ? ink : .white
    }
}
