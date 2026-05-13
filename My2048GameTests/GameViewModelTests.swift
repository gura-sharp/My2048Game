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

    func testRestoringWonBoardUnlocksNeonSkinWithoutCelebration() throws {
        let userDefaults = makeUserDefaults()
        let cells: [Int?] = [
            2, 4, 8, 16,
            32, 64, 128, 256,
            512, 1024, 2048, nil,
            nil, nil, nil, nil
        ]
        try savePersistedGame(cells: cells, score: 4096, to: userDefaults)

        let viewModel = GameViewModel(userDefaults: userDefaults)

        XCTAssertTrue(viewModel.isNeonSkinUnlocked)
        XCTAssertTrue(userDefaults.bool(forKey: "neonSkinUnlocked"))
        XCTAssertFalse(viewModel.didUnlockNeonSkin)
        XCTAssertEqual(viewModel.status, .won)
    }

    func testWonStatusPromptsNextTarget() {
        XCTAssertEqual(GameStatus.won.title, "2048 Cleared")
        XCTAssertEqual(GameStatus.won.message, "Aim for 4096")
    }

    func testSelectingAIBattleStartsSeparateOpponentBoard() {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())

        viewModel.setGameMode(.aiBattle)

        XCTAssertEqual(viewModel.gameMode, .aiBattle)
        XCTAssertEqual(viewModel.status, .battlePlaying)
        XCTAssertEqual(viewModel.score, 0)
        XCTAssertEqual(viewModel.opponentScore, 0)
        XCTAssertEqual(viewModel.board.cells.compactMap { $0 }.count, 2)
        XCTAssertEqual(viewModel.opponentBoard.cells.compactMap { $0 }.count, 2)
        XCTAssertFalse(viewModel.canUndo)
    }

    func testSelectedGameModePersistsAcrossLaunches() {
        let userDefaults = makeUserDefaults()

        let viewModel = GameViewModel(userDefaults: userDefaults)
        viewModel.setGameMode(.aiBattle)
        let restoredViewModel = GameViewModel(userDefaults: userDefaults)

        XCTAssertEqual(restoredViewModel.gameMode, .aiBattle)
        XCTAssertEqual(restoredViewModel.status, .battlePlaying)
    }

    func testBattleStatusCopyExplainsRaceGoal() {
        XCTAssertEqual(GameStatus.battlePlaying.title, "AI Battle")
        XCTAssertEqual(GameStatus.battlePlaying.message, "Reach 2048 first")
        XCTAssertEqual(GameStatus.battleWon.title, "Victory")
        XCTAssertEqual(GameStatus.battleLost.title, "Defeat")
    }

    #if DEBUG
    func testDebugPrepareBoardBefore2048ClearCreatesMergeReadyBoard() {
        let userDefaults = makeUserDefaults()
        userDefaults.set(true, forKey: "neonSkinUnlocked")
        let viewModel = GameViewModel(userDefaults: userDefaults)

        viewModel.prepareBoardBefore2048Clear()

        XCTAssertEqual(
            viewModel.board.cells,
            [
                1024, 1024, nil, nil,
                2, 4, 8, 16,
                nil, nil, nil, nil,
                nil, nil, nil, nil
            ]
        )
        XCTAssertEqual(viewModel.score, 0)
        XCTAssertEqual(viewModel.status, .playing)
        XCTAssertFalse(viewModel.canUndo)
        XCTAssertFalse(viewModel.isNeonSkinUnlocked)
        XCTAssertFalse(userDefaults.bool(forKey: "neonSkinUnlocked"))
        XCTAssertFalse(viewModel.didUnlockNeonSkin)
    }

    func testDebugPrepareBoardBefore2048ClearKeepsBattleModePlayable() {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())
        viewModel.setGameMode(.aiBattle)

        viewModel.prepareBoardBefore2048Clear()

        XCTAssertEqual(
            viewModel.board.cells,
            [
                1024, 1024, nil, nil,
                2, 4, 8, 16,
                nil, nil, nil, nil,
                nil, nil, nil, nil
            ]
        )
        XCTAssertEqual(viewModel.status, .battlePlaying)
        XCTAssertEqual(viewModel.score, 0)
        XCTAssertEqual(viewModel.opponentScore, 0)
        XCTAssertEqual(viewModel.opponentBoard.cells.compactMap { $0 }.count, 2)
        XCTAssertFalse(viewModel.canUndo)
    }

    func testBattleDebugBoardCanWinOnNextMove() async {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())
        viewModel.setGameMode(.aiBattle)
        viewModel.prepareBoardBefore2048Clear()

        viewModel.move(.left)
        try? await Task.sleep(nanoseconds: 180_000_000)

        XCTAssertEqual(viewModel.status, .battleWon)
        XCTAssertFalse(viewModel.isNeonSkinUnlocked)
        XCTAssertFalse(viewModel.didUnlockNeonSkin)
    }
    #endif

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
