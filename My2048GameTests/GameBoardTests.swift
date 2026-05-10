import XCTest
@testable import My2048Game

@MainActor
final class GameBoardTests: XCTestCase {
    func testResetCreatesInitialBoardWithTwoTiles() {
        var board = GameBoard()
        var random = FixedRandomNumberGenerator(values: [0, 5, 9, 3])

        board.reset(using: &random)

        XCTAssertEqual(board.cells.compactMap { $0 }.count, 2)
        XCTAssertEqual(board.emptyIndices.count, GameBoard.cellCount - 2)
        XCTAssertTrue(board.cells.compactMap { $0 }.allSatisfy { $0 == 2 || $0 == 4 })
    }

    func testAddRandomTileAddsValidValueToEmptyCell() {
        var board = GameBoard(cells: [
            2, 4, 8, 16,
            32, 64, 128, 256,
            512, 1024, nil, 2,
            4, 8, 16, 32
        ])
        var random = FixedRandomNumberGenerator(values: [0, 9])

        let added = board.addRandomTile(using: &random)

        XCTAssertTrue(added)
        XCTAssertNotNil(board.cells[10])
        XCTAssertTrue(board.cells[10] == 2 || board.cells[10] == 4)
        XCTAssertEqual(board.emptyIndices, [])
    }

    func testAddRandomTileReturnsFalseWhenBoardIsFull() {
        var board = GameBoard(cells: [
            2, 4, 8, 16,
            32, 64, 128, 256,
            512, 1024, 2, 4,
            8, 16, 32, 64
        ])
        var random = FixedRandomNumberGenerator(values: [0])

        XCTAssertFalse(board.addRandomTile(using: &random))
    }

    func testMoveLeftMergesEachTileAtMostOnceAndScoresMergedValues() {
        var board = GameBoard(cells: [
            2, 2, 2, 2,
            4, nil, 4, 4,
            nil, 8, 8, nil,
            16, nil, nil, 16
        ])

        let outcome = board.move(.left)
        board.resolvePendingMerges()

        XCTAssertTrue(outcome.changed)
        XCTAssertEqual(outcome.scoreDelta, 4 + 4 + 8 + 16 + 32)
        XCTAssertEqual(board.cells, [
            4, 4, nil, nil,
            8, 4, nil, nil,
            16, nil, nil, nil,
            32, nil, nil, nil
        ])
    }

    func testMoveRightMergesTowardRightEdge() {
        var board = GameBoard(cells: [
            2, 2, nil, nil,
            4, nil, 4, 4,
            nil, 8, 8, nil,
            16, nil, nil, 16
        ])

        let outcome = board.move(.right)
        board.resolvePendingMerges()

        XCTAssertTrue(outcome.changed)
        XCTAssertEqual(outcome.scoreDelta, 4 + 8 + 16 + 32)
        XCTAssertEqual(board.cells, [
            nil, nil, nil, 4,
            nil, nil, 4, 8,
            nil, nil, nil, 16,
            nil, nil, nil, 32
        ])
    }

    func testMoveUpMergesColumnsTowardTopEdge() {
        var board = GameBoard(cells: [
            2, 4, nil, 16,
            2, nil, 8, nil,
            nil, 4, 8, nil,
            nil, 4, nil, 16
        ])

        let outcome = board.move(.up)
        board.resolvePendingMerges()

        XCTAssertTrue(outcome.changed)
        XCTAssertEqual(outcome.scoreDelta, 4 + 8 + 16 + 32)
        XCTAssertEqual(board.cells, [
            4, 8, 16, 32,
            nil, 4, nil, nil,
            nil, nil, nil, nil,
            nil, nil, nil, nil
        ])
    }

    func testMoveDownMergesColumnsTowardBottomEdge() {
        var board = GameBoard(cells: [
            2, 4, nil, 16,
            2, nil, 8, nil,
            nil, 4, 8, nil,
            nil, 4, nil, 16
        ])

        let outcome = board.move(.down)
        board.resolvePendingMerges()

        XCTAssertTrue(outcome.changed)
        XCTAssertEqual(outcome.scoreDelta, 4 + 8 + 16 + 32)
        XCTAssertEqual(board.cells, [
            nil, nil, nil, nil,
            nil, nil, nil, nil,
            nil, 4, nil, nil,
            4, 8, 16, 32
        ])
    }

    func testMoveReportsNoChangeWhenTilesCannotMove() {
        var board = GameBoard(cells: [
            2, 4, 8, 16,
            32, 64, 128, 256,
            512, 1024, 2, 4,
            8, 16, 32, 64
        ])

        let outcome = board.move(.left)

        XCTAssertFalse(outcome.changed)
        XCTAssertEqual(outcome.scoreDelta, 0)
    }

    func testHasWonWhenBoardContains2048Tile() {
        let board = GameBoard(cells: [
            2, 4, 8, 16,
            32, 64, 128, 256,
            512, 1024, 2048, nil,
            nil, nil, nil, nil
        ])

        XCTAssertTrue(board.hasWon)
    }

    func testGameOverWhenBoardIsFullAndHasNoAdjacentMatches() {
        let board = GameBoard(cells: [
            2, 4, 2, 4,
            4, 2, 4, 2,
            2, 4, 2, 4,
            4, 2, 4, 2
        ])

        XCTAssertFalse(board.canMove)
    }

    func testCanMoveWhenFullBoardHasAdjacentMatch() {
        let board = GameBoard(cells: [
            2, 2, 4, 8,
            16, 32, 64, 128,
            256, 512, 1024, 2,
            4, 8, 16, 32
        ])

        XCTAssertTrue(board.canMove)
    }
}

private struct FixedRandomNumberGenerator: RandomNumberGenerator {
    private var values: [UInt64]
    private var index = 0

    init(values: [UInt64]) {
        self.values = values.isEmpty ? [0] : values
    }

    mutating func next() -> UInt64 {
        defer { index += 1 }
        return values[index % values.count]
    }
}
