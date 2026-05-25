import Foundation

enum GameDirection: CaseIterable {
    case up
    case down
    case left
    case right
}

struct GameTile: Identifiable, Equatable {
    let id: UUID
    var value: Int
    var row: Int
    var column: Int
    var isNew: Bool
    var isMerged: Bool
    var isMergeSource: Bool
    var pendingMergeValue: Int?

    init(
        id: UUID = UUID(),
        value: Int,
        row: Int,
        column: Int,
        isNew: Bool = false,
        isMerged: Bool = false,
        isMergeSource: Bool = false,
        pendingMergeValue: Int? = nil
    ) {
        self.id = id
        self.value = value
        self.row = row
        self.column = column
        self.isNew = isNew
        self.isMerged = isMerged
        self.isMergeSource = isMergeSource
        self.pendingMergeValue = pendingMergeValue
    }
}

struct MoveOutcome {
    let changed: Bool
    let scoreDelta: Int
}

struct GameBoard: Equatable {
    static let size = 4
    static let cellCount = size * size

    private(set) var tiles: [GameTile]

    init(cells: [Int?] = Array(repeating: nil, count: GameBoard.cellCount)) {
        precondition(cells.count == GameBoard.cellCount, "A 2048 board must contain 16 cells.")
        self.tiles = cells.enumerated().compactMap { index, value in
            guard let value else {
                return nil
            }

            return GameTile(
                value: value,
                row: index / GameBoard.size,
                column: index % GameBoard.size
            )
        }
    }

    var cells: [Int?] {
        var values = Array<Int?>(repeating: nil, count: GameBoard.cellCount)

        for tile in tiles {
            values[index(row: tile.row, column: tile.column)] = tile.value
        }

        return values
    }

    var emptyIndices: [Int] {
        cells.indices.filter { cells[$0] == nil }
    }

    var hasWon: Bool {
        hasTile(atLeast: 2048)
    }

    var canMove: Bool {
        !emptyIndices.isEmpty || hasAdjacentMatch
    }

    func hasTile(atLeast targetValue: Int) -> Bool {
        tiles.contains { $0.value >= targetValue }
    }

    mutating func reset<R: RandomNumberGenerator>(using random: inout R) {
        tiles = []
        addRandomTile(using: &random)
        addRandomTile(using: &random)
    }

    @discardableResult
    mutating func addRandomTile<R: RandomNumberGenerator>(using random: inout R) -> Bool {
        addRandomTile(value: Int.random(in: 1...10, using: &random) == 1 ? 4 : 2, using: &random)
    }

    @discardableResult
    mutating func addRandomTile<R: RandomNumberGenerator>(value: Int, using random: inout R) -> Bool {
        let emptyCells = emptyIndices

        guard let index = emptyCells.randomElement(using: &random) else {
            return false
        }

        tiles.append(
            GameTile(
                value: value,
                row: index / GameBoard.size,
                column: index % GameBoard.size,
                isNew: true
            )
        )
        return true
    }

    @discardableResult
    mutating func move(_ direction: GameDirection) -> MoveOutcome {
        clearAnimationMarkers()

        let previousCells = cells
        let grid = tileGrid()
        var movedTiles: [GameTile] = []
        var scoreDelta = 0

        for lineIndex in 0..<GameBoard.size {
            let indices = self.indices(for: direction, lineIndex: lineIndex)
            let lineTiles = indices.compactMap { row, column in
                grid[row][column]
            }

            var tileIndex = 0
            var targetIndex = 0

            while tileIndex < lineTiles.count {
                var current = lineTiles[tileIndex]
                let target = indices[targetIndex]

                if tileIndex + 1 < lineTiles.count,
                   current.value == lineTiles[tileIndex + 1].value {
                    var mergeSource = lineTiles[tileIndex + 1]
                    let combinedValue = current.value * 2

                    current.row = target.row
                    current.column = target.column
                    current.pendingMergeValue = combinedValue

                    mergeSource.row = target.row
                    mergeSource.column = target.column
                    mergeSource.isMergeSource = true

                    movedTiles.append(current)
                    movedTiles.append(mergeSource)
                    scoreDelta += combinedValue
                    tileIndex += 2
                } else {
                    current.row = target.row
                    current.column = target.column
                    movedTiles.append(current)
                    tileIndex += 1
                }

                targetIndex += 1
            }
        }

        tiles = movedTiles.sorted { lhs, rhs in
            index(row: lhs.row, column: lhs.column) < index(row: rhs.row, column: rhs.column)
        }

        return MoveOutcome(
            changed: previousCells != cells,
            scoreDelta: scoreDelta
        )
    }

    mutating func clearAnimationMarkers() {
        for index in tiles.indices {
            tiles[index].isNew = false
            tiles[index].isMerged = false
        }
    }

    mutating func resolvePendingMerges() {
        tiles.removeAll { $0.isMergeSource }

        for index in tiles.indices {
            if let pendingMergeValue = tiles[index].pendingMergeValue {
                tiles[index].value = pendingMergeValue
                tiles[index].pendingMergeValue = nil
                tiles[index].isMerged = true
            }
        }

        tiles.sort { lhs, rhs in
            lhs.row * GameBoard.size + lhs.column < rhs.row * GameBoard.size + rhs.column
        }
    }

    private var hasAdjacentMatch: Bool {
        let cells = cells

        for row in 0..<GameBoard.size {
            for column in 0..<GameBoard.size {
                let current = cells[index(row: row, column: column)]

                if column < GameBoard.size - 1,
                   current == cells[index(row: row, column: column + 1)] {
                    return true
                }

                if row < GameBoard.size - 1,
                   current == cells[index(row: row + 1, column: column)] {
                    return true
                }
            }
        }

        return false
    }

    private func tileGrid() -> [[GameTile?]] {
        var grid = Array(
            repeating: Array<GameTile?>(repeating: nil, count: GameBoard.size),
            count: GameBoard.size
        )

        for tile in tiles {
            grid[tile.row][tile.column] = tile
        }

        return grid
    }

    private func indices(for direction: GameDirection, lineIndex: Int) -> [(row: Int, column: Int)] {
        switch direction {
        case .left:
            (0..<GameBoard.size).map { (row: lineIndex, column: $0) }
        case .right:
            (0..<GameBoard.size).reversed().map { (row: lineIndex, column: $0) }
        case .up:
            (0..<GameBoard.size).map { (row: $0, column: lineIndex) }
        case .down:
            (0..<GameBoard.size).reversed().map { (row: $0, column: lineIndex) }
        }
    }

    private func index(row: Int, column: Int) -> Int {
        row * GameBoard.size + column
    }
}
