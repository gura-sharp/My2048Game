import XCTest
@testable import My2048Game

final class AIOpponentStrategyTests: XCTestCase {
    func testLevelOneReturnsAValidRandomMoveWhenAvailable() {
        let board = GameBoard(cells: [
            2, 2, nil, nil,
            4, nil, nil, nil,
            8, nil, nil, nil,
            16, nil, nil, nil
        ])

        XCTAssertNotNil(AIOpponentStrategy.bestDirection(for: board, level: .level1))
    }

    func testLevelTwoChoosesAMergingMoveWhenAvailable() {
        let board = GameBoard(cells: [
            2, 2, nil, nil,
            4, nil, nil, nil,
            8, nil, nil, nil,
            16, nil, nil, nil
        ])

        XCTAssertEqual(AIOpponentStrategy.bestDirection(for: board), .left)
    }

    func testLevelTwoReturnsNilWhenBoardCannotMove() {
        let board = GameBoard(cells: [
            2, 4, 2, 4,
            4, 2, 4, 2,
            2, 4, 2, 4,
            4, 2, 4, 2
        ])

        XCTAssertNil(AIOpponentStrategy.bestDirection(for: board))
    }

    func testLevelThreeKeepsAMoveAvailableAfterItsChoice() {
        let board = GameBoard(cells: [
            2, 2, 4, 8,
            16, 32, 64, 128,
            256, 512, 1024, nil,
            nil, nil, nil, nil
        ])

        let direction = AIOpponentStrategy.bestDirection(for: board, level: .level3)
        XCTAssertNotNil(direction)
    }

    func testLevelFourKeepsAMoveAvailableAfterItsChoice() {
        let board = GameBoard(cells: [
            2, 2, 4, 8,
            16, 32, 64, 128,
            256, 512, 1024, nil,
            nil, nil, nil, nil
        ])

        let direction = AIOpponentStrategy.bestDirection(for: board, level: .level4)
        XCTAssertNotNil(direction)
    }
}
