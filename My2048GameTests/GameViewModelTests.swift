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

    func testRestoringHighTileBoardUnlocksTileAchievementsAndRankPoints() throws {
        let userDefaults = makeUserDefaults()
        let cells: [Int?] = [
            2, 4, 8, 16,
            32, 64, 128, 256,
            512, 1024, 2048, 4096,
            nil, nil, nil, nil
        ]
        try savePersistedGame(cells: cells, score: 8192, to: userDefaults)

        let viewModel = GameViewModel(userDefaults: userDefaults)

        XCTAssertTrue(viewModel.isAchievementUnlocked(.tile1024))
        XCTAssertTrue(viewModel.isAchievementUnlocked(.tile2048))
        XCTAssertTrue(viewModel.isAchievementUnlocked(.tile4096))
        XCTAssertEqual(viewModel.rankPoints, 330)
        XCTAssertEqual(viewModel.currentRank, .gold)
    }

    func testRankLabelVisibilityPersists() {
        let userDefaults = makeUserDefaults()
        let viewModel = GameViewModel(userDefaults: userDefaults)

        viewModel.isRankLabelVisible = false
        let restoredViewModel = GameViewModel(userDefaults: userDefaults)

        XCTAssertFalse(restoredViewModel.isRankLabelVisible)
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

    func testSelectingAILevelFourInsideAIBattleStartsAttackBattle() {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())

        viewModel.setGameMode(.aiBattle)
        viewModel.setAILevel(.level4)

        XCTAssertEqual(viewModel.gameMode, .aiBattle)
        XCTAssertEqual(viewModel.selectedAILevel, .level4)
        XCTAssertEqual(viewModel.status, .battlePlaying)
        XCTAssertEqual(viewModel.board.cells.compactMap { $0 }.count, 2)
        XCTAssertEqual(viewModel.opponentBoard.cells.compactMap { $0 }.count, 2)
        XCTAssertNil(viewModel.battleAttackValue)
        XCTAssertNil(viewModel.playerPendingGarbageAttack)
    }

    func testAILevelSelectionPauseSurvivesLevelChange() {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())

        viewModel.setGameMode(.aiBattle)
        viewModel.setAIOpponentPaused(true)
        viewModel.setAILevel(.level4)

        XCTAssertTrue(viewModel.isAIOpponentPaused)
        XCTAssertEqual(viewModel.selectedAILevel, .level4)

        viewModel.setAIOpponentPaused(false)

        XCTAssertFalse(viewModel.isAIOpponentPaused)
    }

    func testSelectedGameModePersistsAcrossLaunches() {
        let userDefaults = makeUserDefaults()

        let viewModel = GameViewModel(userDefaults: userDefaults)
        viewModel.setGameMode(.aiBattle)
        let restoredViewModel = GameViewModel(userDefaults: userDefaults)

        XCTAssertEqual(restoredViewModel.gameMode, .aiBattle)
        XCTAssertEqual(restoredViewModel.status, .battlePlaying)
    }

    func testSelectedAILevelAndBattleTargetPersistAcrossLaunches() {
        let userDefaults = makeUserDefaults()

        let viewModel = GameViewModel(userDefaults: userDefaults)
        viewModel.setAILevel(.level3)
        viewModel.setBattleTarget(.tile1024)
        let restoredViewModel = GameViewModel(userDefaults: userDefaults)

        XCTAssertEqual(restoredViewModel.selectedAILevel, .level3)
        XCTAssertEqual(restoredViewModel.selectedBattleTarget, .tile1024)
    }

    func testSelectingGameCenterBattleStartsLocalBattleBoard() {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())

        viewModel.setGameMode(.gameCenterBattle)

        XCTAssertEqual(viewModel.gameMode, .gameCenterBattle)
        XCTAssertEqual(viewModel.status, .battlePlaying)
        XCTAssertEqual(viewModel.score, 0)
        XCTAssertEqual(viewModel.opponentScore, 0)
        XCTAssertEqual(viewModel.board.cells.compactMap { $0 }.count, 2)
        XCTAssertEqual(viewModel.opponentBoard.cells.compactMap { $0 }.count, 0)
        XCTAssertFalse(viewModel.canUndo)
    }

    func testBattleStatusCopyExplainsRaceGoal() {
        XCTAssertEqual(GameStatus.battlePlaying.title, "AI Battle")
        XCTAssertEqual(GameStatus.battlePlaying.message, "Charge attacks, reach 2048")
        XCTAssertEqual(GameStatus.battleWon.title, "Victory")
        XCTAssertEqual(GameStatus.battleLost.title, "Defeat")
    }

    func testBattleTargetCanBeSetTo1024() {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())

        viewModel.setBattleTarget(.tile1024)

        XCTAssertEqual(viewModel.selectedBattleTarget, .tile1024)
    }

    func testBattleTarget1024CanEndRoomMatchFromOpponentBoard() {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())
        viewModel.setGameMode(.gameCenterBattle)
        viewModel.setBattleTarget(.tile1024)

        viewModel.receiveGameCenterState(
            GameCenterBattleState(
                cells: [
                    1024, nil, nil, nil,
                    nil, nil, nil, nil,
                    nil, nil, nil, nil,
                    nil, nil, nil, nil
                ],
                score: 0,
                outcome: .playing
            )
        )

        XCTAssertEqual(viewModel.status, .battleLost)
    }

    func testBattleAttackRulesUnlockAndGrowGarbageTile() {
        XCTAssertNil(BattleAttackRules.tileValue(for: 127))
        XCTAssertEqual(BattleAttackRules.tileValue(for: 128), 8)
        XCTAssertEqual(BattleAttackRules.tileValue(for: 256), 16)
        XCTAssertEqual(BattleAttackRules.tileValue(for: 512), 32)
        XCTAssertEqual(BattleAttackRules.tileValue(for: 1024), 64)
        XCTAssertEqual(BattleAttackRules.nextTileValue(for: 129), 16)
        XCTAssertEqual(BattleAttackRules.cappedCharge(9999), 1024)
    }

    func testReceivingGameCenterAttackShowsThreeMoveWarning() {
        let viewModel = GameViewModel(userDefaults: makeUserDefaults())
        viewModel.setGameMode(.gameCenterBattle)

        viewModel.receiveGameCenterState(
            GameCenterBattleState(
                cells: Array(repeating: nil, count: GameBoard.cellCount),
                score: 0,
                outcome: .playing,
                sentAttackID: 1,
                sentAttackValue: 16
            )
        )

        XCTAssertEqual(viewModel.playerPendingGarbageAttack, PendingGarbageAttack(value: 16, movesRemaining: 3))
    }

    func testFiveRoomMatchWinsUnlockAchievement() {
        let userDefaults = makeUserDefaults()
        let viewModel = GameViewModel(userDefaults: userDefaults)
        viewModel.setGameMode(.gameCenterBattle)

        for winIndex in 1...5 {
            viewModel.receiveGameCenterState(
                GameCenterBattleState(
                    cells: Array(repeating: nil, count: GameBoard.cellCount),
                    score: 0,
                    outcome: .gameOver
                )
            )

            XCTAssertEqual(viewModel.roomMatchWinCount, winIndex)

            if winIndex < 5 {
                viewModel.newGame()
            }
        }

        XCTAssertTrue(viewModel.isAchievementUnlocked(.roomMatch5Wins))
        XCTAssertTrue(userDefaults.stringArray(forKey: "unlockedAchievementIDs")?.contains(GameAchievement.roomMatch5Wins.rawValue) ?? false)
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
        XCTAssertFalse(viewModel.isOverclockSkinUnlocked)
        XCTAssertFalse(userDefaults.bool(forKey: "overclockSkinUnlocked"))
        XCTAssertFalse(viewModel.didUnlockOverclockSkin)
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
        XCTAssertFalse(viewModel.isOverclockSkinUnlocked)
        XCTAssertFalse(viewModel.didUnlockOverclockSkin)
    }

    func testDefeatingAILevelFourUnlocksOverclockSkin() async {
        let userDefaults = makeUserDefaults()
        let viewModel = GameViewModel(userDefaults: userDefaults)
        viewModel.setAILevel(.level4)
        viewModel.setGameMode(.aiBattle)
        viewModel.prepareBoardBefore2048Clear()

        viewModel.move(.left)
        try? await Task.sleep(nanoseconds: 180_000_000)

        XCTAssertEqual(viewModel.status, .battleWon)
        XCTAssertTrue(viewModel.isOverclockSkinUnlocked)
        XCTAssertTrue(userDefaults.bool(forKey: "overclockSkinUnlocked"))
        XCTAssertTrue(viewModel.didUnlockOverclockSkin)
        XCTAssertTrue(viewModel.isAchievementUnlocked(.aiLevel4Victory))
    }

    func testClearing2048WithoutUndoUnlocksCleanAchievement() async {
        let userDefaults = makeUserDefaults()
        let viewModel = GameViewModel(userDefaults: userDefaults)
        viewModel.prepareBoardBefore2048Clear()

        viewModel.move(.left)
        try? await Task.sleep(nanoseconds: 180_000_000)

        XCTAssertEqual(viewModel.status, .won)
        XCTAssertTrue(viewModel.isAchievementUnlocked(.noUndo2048))
        XCTAssertTrue(viewModel.isAchievementUnlocked(.tile2048))
    }

    func testDefeatingAILevelThreeDoesNotUnlockOverclockSkin() async {
        let userDefaults = makeUserDefaults()
        let viewModel = GameViewModel(userDefaults: userDefaults)
        viewModel.setAILevel(.level3)
        viewModel.setGameMode(.aiBattle)
        viewModel.prepareBoardBefore2048Clear()

        viewModel.move(.left)
        try? await Task.sleep(nanoseconds: 180_000_000)

        XCTAssertEqual(viewModel.status, .battleWon)
        XCTAssertFalse(viewModel.isOverclockSkinUnlocked)
        XCTAssertFalse(userDefaults.bool(forKey: "overclockSkinUnlocked"))
        XCTAssertFalse(viewModel.didUnlockOverclockSkin)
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
