import XCTest
@testable import My2048Game

@MainActor
final class GameViewModelTests: XCTestCase {
    func testRestoresSavedBoardAndScoreOnLaunch() throws {
        let userDefaults = makeUserDefaults()
        let cells: [Int?] = [
            2, 4, nil, nil,
            nil, 8, nil, nil,
            nil, nil, 16, nil,
            nil, nil, nil, 32
        ]
        try savePersistedGame(cells: cells, score: 128, to: userDefaults)

        let viewModel = GameViewModel(userDefaults: userDefaults)

        XCTAssertEqual(viewModel.board.cells, cells)
        XCTAssertEqual(viewModel.score, 128)
        XCTAssertEqual(viewModel.bestScore, 128)
    }

    func testNewGameOverwritesSavedBoardAndScore() throws {
        let userDefaults = makeUserDefaults()
        let cells: [Int?] = [
            2, 4, 8, 16,
            32, 64, 128, 256,
            512, 1024, 2048, nil,
            nil, nil, nil, nil
        ]
        try savePersistedGame(cells: cells, score: 4096, to: userDefaults)

        let viewModel = GameViewModel(userDefaults: userDefaults)
        viewModel.newGame()

        let savedGame = try loadPersistedGame(from: userDefaults)
        XCTAssertEqual(savedGame.score, 0)
        XCTAssertEqual(savedGame.cells.compactMap { $0 }.count, 2)
        XCTAssertEqual(viewModel.score, 0)
        XCTAssertEqual(viewModel.board.cells.compactMap { $0 }.count, 2)
    }

    private func makeUserDefaults() -> UserDefaults {
        let suiteName = "My2048GameTests.\(UUID().uuidString)"
        let userDefaults = UserDefaults(suiteName: suiteName)!
        userDefaults.removePersistentDomain(forName: suiteName)
        return userDefaults
    }

    private func savePersistedGame(cells: [Int?], score: Int, to userDefaults: UserDefaults) throws {
        let data = try JSONEncoder().encode(PersistedGame(cells: cells, score: score))
        userDefaults.set(data, forKey: "savedGame")
    }

    private func loadPersistedGame(from userDefaults: UserDefaults) throws -> PersistedGame {
        let data = try XCTUnwrap(userDefaults.data(forKey: "savedGame"))
        return try JSONDecoder().decode(PersistedGame.self, from: data)
    }
}

private struct PersistedGame: Codable {
    let cells: [Int?]
    let score: Int
}
