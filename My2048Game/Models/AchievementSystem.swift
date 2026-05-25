import Foundation

enum GameAchievement: String, CaseIterable, Identifiable {
    case tile1024
    case tile2048
    case tile4096
    case aiLevel4Victory
    case roomMatch5Wins
    case noUndo2048

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tile1024:
            "1024 Reached"
        case .tile2048:
            "2048 Cleared"
        case .tile4096:
            "4096 Breakthrough"
        case .aiLevel4Victory:
            "AI Level 4 Slayer"
        case .roomMatch5Wins:
            "Room Match Veteran"
        case .noUndo2048:
            "Clean 2048"
        }
    }

    var detail: String {
        switch self {
        case .tile1024:
            "Create a 1024 tile."
        case .tile2048:
            "Create a 2048 tile."
        case .tile4096:
            "Create a 4096 tile."
        case .aiLevel4Victory:
            "Defeat AI Level 4."
        case .roomMatch5Wins:
            "Win 5 room matches."
        case .noUndo2048:
            "Create a 2048 tile without using undo."
        }
    }

    var points: Int {
        switch self {
        case .tile1024:
            50
        case .tile2048:
            100
        case .tile4096:
            180
        case .aiLevel4Victory:
            150
        case .roomMatch5Wins:
            160
        case .noUndo2048:
            120
        }
    }

    var iconName: String {
        switch self {
        case .tile1024:
            "square.grid.2x2.fill"
        case .tile2048:
            "sparkles"
        case .tile4096:
            "flame.fill"
        case .aiLevel4Victory:
            "bolt.fill"
        case .roomMatch5Wins:
            "person.2.fill"
        case .noUndo2048:
            "arrow.uturn.backward.circle"
        }
    }
}

enum PlayerRank: String, CaseIterable, Identifiable {
    case rookie = "Rookie"
    case bronze = "Bronze"
    case silver = "Silver"
    case gold = "Gold"
    case platinum = "Platinum"
    case champion = "Champion"

    var id: String { rawValue }

    var minimumPoints: Int {
        switch self {
        case .rookie:
            0
        case .bronze:
            50
        case .silver:
            150
        case .gold:
            300
        case .platinum:
            500
        case .champion:
            700
        }
    }

    var shortLabel: String {
        switch self {
        case .rookie:
            "ROOKIE"
        case .bronze:
            "BRONZE"
        case .silver:
            "SILVER"
        case .gold:
            "GOLD"
        case .platinum:
            "PLATINUM"
        case .champion:
            "CHAMPION"
        }
    }

    var systemImageName: String {
        switch self {
        case .rookie:
            "shield"
        case .bronze:
            "shield.fill"
        case .silver:
            "seal.fill"
        case .gold:
            "star.circle.fill"
        case .platinum:
            "hexagon.fill"
        case .champion:
            "crown.fill"
        }
    }

    static func rank(for points: Int) -> PlayerRank {
        allCases.last { points >= $0.minimumPoints } ?? .rookie
    }

    static func nextRank(after rank: PlayerRank) -> PlayerRank? {
        guard let index = allCases.firstIndex(of: rank) else {
            return nil
        }

        return allCases.dropFirst(index + 1).first
    }
}
