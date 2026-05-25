import Foundation

enum AIOpponentLevel: String, CaseIterable, Identifiable {
    case level1
    case level2
    case level3
    case level4

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .level1:
            "Level 1"
        case .level2:
            "Level 2"
        case .level3:
            "Level 3"
        case .level4:
            "Level 4"
        }
    }

    var subtitle: String {
        switch self {
        case .level1:
            "Random moves"
        case .level2:
            "Score and space focused"
        case .level3:
            "Tactical play with light garbage"
        case .level4:
            "Deep play with sharp garbage"
        }
    }

    var canSendGarbage: Bool {
        switch self {
        case .level1, .level2:
            false
        case .level3, .level4:
            true
        }
    }
}

struct AIOpponentStrategy {
    static func bestDirection(for board: GameBoard, level: AIOpponentLevel = .level2) -> GameDirection? {
        if level == .level1 {
            return validDirections(for: board).randomElement()
        }

        let candidates = GameDirection.allCases.compactMap { direction -> (direction: GameDirection, score: Int)? in
            var nextBoard = board
            let outcome = nextBoard.move(direction)

            guard outcome.changed else {
                return nil
            }

            nextBoard.resolvePendingMerges()

            return (
                direction: direction,
                score: score(board: nextBoard, mergeScore: outcome.scoreDelta, level: level)
            )
        }

        return candidates.max { lhs, rhs in
            lhs.score < rhs.score
        }?.direction
    }

    private static func score(board: GameBoard, mergeScore: Int, level: AIOpponentLevel) -> Int {
        switch level {
        case .level1:
            0
        case .level2:
            levelTwoScore(board: board, mergeScore: mergeScore)
        case .level3:
            levelThreeScore(board: board, mergeScore: mergeScore)
        case .level4:
            levelFourScore(board: board, mergeScore: mergeScore)
        }
    }

    private static func validDirections(for board: GameBoard) -> [GameDirection] {
        GameDirection.allCases.filter { direction in
            var nextBoard = board
            return nextBoard.move(direction).changed
        }
    }

    private static func levelTwoScore(board: GameBoard, mergeScore: Int) -> Int {
        let maxTile = board.tiles.map(\.value).max() ?? 0
        let maxTileCornerBonus = board.tiles.contains { tile in
            tile.value == maxTile && isCorner(row: tile.row, column: tile.column)
        } ? 360 : 0
        let edgeBonus = board.tiles.reduce(0) { partialResult, tile in
            partialResult + (isEdge(row: tile.row, column: tile.column) ? min(tile.value, 512) / 4 : 0)
        }

        return mergeScore * 4
            + board.emptyIndices.count * 90
            + maxTileCornerBonus
            + edgeBonus
    }

    private static func levelThreeScore(board: GameBoard, mergeScore: Int) -> Int {
        let nextMoveScore = GameDirection.allCases.compactMap { direction -> Int? in
            var nextBoard = board
            let outcome = nextBoard.move(direction)

            guard outcome.changed else {
                return nil
            }

            nextBoard.resolvePendingMerges()
            return levelTwoScore(board: nextBoard, mergeScore: outcome.scoreDelta)
        }.max() ?? -600

        return levelTwoScore(board: board, mergeScore: mergeScore)
            + nextMoveScore / 4
            + possibleMergeScore(on: board) * 6
            + monotonicityScore(on: board) * 2
            - roughnessPenalty(on: board) / 2
            - trappedMaxTilePenalty(on: board) / 2
    }

    private static func levelFourScore(board: GameBoard, mergeScore: Int) -> Int {
        let nextMoveScore = GameDirection.allCases.compactMap { direction -> Int? in
            var nextBoard = board
            let outcome = nextBoard.move(direction)

            guard outcome.changed else {
                return nil
            }

            nextBoard.resolvePendingMerges()
            return levelTwoScore(board: nextBoard, mergeScore: outcome.scoreDelta)
                + possibleMergeScore(on: nextBoard) * 4
        }.max() ?? -1_200

        return levelTwoScore(board: board, mergeScore: mergeScore)
            + nextMoveScore / 2
            + possibleMergeScore(on: board) * 12
            + monotonicityScore(on: board) * 5
            - roughnessPenalty(on: board)
            - trappedMaxTilePenalty(on: board)
    }

    private static func possibleMergeScore(on board: GameBoard) -> Int {
        let cells = board.cells
        var score = 0

        for row in 0..<GameBoard.size {
            for column in 0..<GameBoard.size {
                guard let value = cells[index(row: row, column: column)] else {
                    continue
                }

                if column < GameBoard.size - 1,
                   value == cells[index(row: row, column: column + 1)] {
                    score += min(value * 2, 512)
                }

                if row < GameBoard.size - 1,
                   value == cells[index(row: row + 1, column: column)] {
                    score += min(value * 2, 512)
                }
            }
        }

        return score
    }

    private static func monotonicityScore(on board: GameBoard) -> Int {
        let cells = board.cells.map { $0 ?? 0 }
        let rows = (0..<GameBoard.size).map { row in
            (0..<GameBoard.size).map { column in cells[index(row: row, column: column)] }
        }
        let columns = (0..<GameBoard.size).map { column in
            (0..<GameBoard.size).map { row in cells[index(row: row, column: column)] }
        }

        return (rows + columns).reduce(0) { partialResult, line in
            partialResult + max(monotonicLineScore(line), monotonicLineScore(line.reversed()))
        }
    }

    private static func monotonicLineScore<S: Sequence>(_ line: S) -> Int where S.Element == Int {
        let values = Array(line)
        guard values.count > 1 else {
            return 0
        }

        return zip(values, values.dropFirst()).reduce(0) { partialResult, pair in
            let (left, right) = pair
            return partialResult + (left >= right ? 24 : -18)
        }
    }

    private static func roughnessPenalty(on board: GameBoard) -> Int {
        let cells = board.cells.map { $0 ?? 0 }
        var penalty = 0

        for row in 0..<GameBoard.size {
            for column in 0..<GameBoard.size {
                let value = cells[index(row: row, column: column)]

                if column < GameBoard.size - 1 {
                    penalty += abs(value - cells[index(row: row, column: column + 1)]) / 12
                }

                if row < GameBoard.size - 1 {
                    penalty += abs(value - cells[index(row: row + 1, column: column)]) / 12
                }
            }
        }

        return penalty
    }

    private static func trappedMaxTilePenalty(on board: GameBoard) -> Int {
        guard let maxTile = board.tiles.map(\.value).max(),
              let tile = board.tiles.first(where: { $0.value == maxTile }) else {
            return 0
        }

        return isCorner(row: tile.row, column: tile.column) ? 0 : min(maxTile, 1024) / 2
    }

    private static func isCorner(row: Int, column: Int) -> Bool {
        (row == 0 || row == GameBoard.size - 1) && (column == 0 || column == GameBoard.size - 1)
    }

    private static func isEdge(row: Int, column: Int) -> Bool {
        row == 0 || row == GameBoard.size - 1 || column == 0 || column == GameBoard.size - 1
    }

    private static func index(row: Int, column: Int) -> Int {
        row * GameBoard.size + column
    }
}
