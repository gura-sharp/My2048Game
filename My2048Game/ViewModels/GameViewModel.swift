import Combine
import Foundation
import SwiftUI

@MainActor
final class GameViewModel: ObservableObject {
    @Published private(set) var board = GameBoard()
    @Published private(set) var score = 0
    @Published private(set) var bestScore: Int
    @Published private(set) var status: GameStatus = .playing
    @Published private(set) var canUndo = false
    @Published private(set) var isNeonSkinUnlocked: Bool
    @Published private(set) var didUnlockNeonSkin = false
    @Published private(set) var isOverclockSkinUnlocked: Bool
    @Published private(set) var didUnlockOverclockSkin = false
    @Published private(set) var gameMode: GameMode = .solo
    @Published private(set) var selectedAILevel: AIOpponentLevel = .level1
    @Published private(set) var selectedBattleTarget: BattleTargetTile = .tile2048
    @Published private(set) var opponentBoard = GameBoard()
    @Published private(set) var opponentScore = 0
    @Published private(set) var battleAttackCharge = 0
    @Published private(set) var battleAttackValue: Int?
    @Published private(set) var opponentBattleAttackCharge = 0
    @Published private(set) var opponentBattleAttackValue: Int?
    @Published private(set) var playerPendingGarbageAttack: PendingGarbageAttack?
    @Published private(set) var opponentPendingGarbageAttack: PendingGarbageAttack?
    @Published private(set) var unlockedAchievementIDs: Set<String>
    @Published private(set) var roomMatchWinCount: Int
    @Published var isRankLabelVisible: Bool {
        didSet {
            userDefaults.set(isRankLabelVisible, forKey: rankLabelVisibleKey)
        }
    }
    @Published private(set) var isAIOpponentPaused = false

    var canSendBattleAttack: Bool {
        gameMode.isBattle
            && status == .battlePlaying
            && battleAttackValue != nil
            && opponentPendingGarbageAttack == nil
    }

    var rankPoints: Int {
        unlockedAchievementIDs.reduce(0) { partialResult, id in
            partialResult + (GameAchievement(rawValue: id)?.points ?? 0)
        }
    }

    var currentRank: PlayerRank {
        PlayerRank.rank(for: rankPoints)
    }

    var nextRank: PlayerRank? {
        PlayerRank.nextRank(after: currentRank)
    }

    var unlockedAchievementCount: Int {
        unlockedAchievementIDs.count
    }

    private let bestScoreKey = "bestScore"
    private let savedGameKey = "savedGame"
    private let neonSkinUnlockedKey = "neonSkinUnlocked"
    private let overclockSkinUnlockedKey = "overclockSkinUnlocked"
    private let gameModeKey = "selectedGameMode"
    private let aiLevelKey = "selectedAILevel"
    private let battleTargetKey = "selectedBattleTarget"
    private let unlockedAchievementsKey = "unlockedAchievementIDs"
    private let roomMatchWinCountKey = "roomMatchWinCount"
    private let rankLabelVisibleKey = "rankLabelVisible"
    private let userDefaults: UserDefaults
    private let gameCenterService: GameCenterBattleService?
    private var isResolvingMove = false
    private var isOpponentResolvingMove = false
    private var queuedMoveDirection: GameDirection?
    private var undoUsedThisGame = false
    private var undoSnapshot: GameSnapshot?
    private var opponentLoopTask: Task<Void, Never>?
    private var sentAttackID = 0
    private var sentAttackValue: Int?
    private var lastReceivedAttackID = 0
    private var battleWinRecordedThisRound = false

    init(userDefaults: UserDefaults = .standard, gameCenterService: GameCenterBattleService? = nil) {
        self.userDefaults = userDefaults
        self.gameCenterService = gameCenterService
        self.bestScore = userDefaults.integer(forKey: bestScoreKey)
        self.isNeonSkinUnlocked = userDefaults.bool(forKey: neonSkinUnlockedKey)
        self.isOverclockSkinUnlocked = userDefaults.bool(forKey: overclockSkinUnlockedKey)
        self.unlockedAchievementIDs = Set(userDefaults.stringArray(forKey: unlockedAchievementsKey) ?? [])
        self.roomMatchWinCount = userDefaults.integer(forKey: roomMatchWinCountKey)
        self.isRankLabelVisible = userDefaults.object(forKey: rankLabelVisibleKey) as? Bool ?? true
        self.gameMode = GameMode(rawValue: userDefaults.string(forKey: gameModeKey) ?? "") ?? .solo
        self.selectedAILevel = AIOpponentLevel(rawValue: userDefaults.string(forKey: aiLevelKey) ?? "") ?? .level1
        self.selectedBattleTarget = BattleTargetTile(rawValue: userDefaults.integer(forKey: battleTargetKey)) ?? .tile2048

        if gameMode.isAIBattle {
            startAIBattle()
        } else if gameMode == .gameCenterBattle {
            startGameCenterBattle()
        } else if !restoreSavedGame() {
            newGame()
        }
    }

    deinit {
        opponentLoopTask?.cancel()
    }

    func newGame() {
        switch gameMode {
        case .solo:
            startSoloGame()
        case .aiBattle:
            startAIBattle()
        case .gameCenterBattle:
            startGameCenterBattle()
        }
    }

    func setGameMode(_ mode: GameMode) {
        guard gameMode != mode else {
            return
        }

        gameMode = mode
        userDefaults.set(mode.rawValue, forKey: gameModeKey)

        switch mode {
        case .solo:
            stopAIOpponentLoop()
            if !restoreSavedGame() {
                startSoloGame()
            }
        case .aiBattle:
            startAIBattle()
        case .gameCenterBattle:
            startGameCenterBattle()
        }
    }

    func setAILevel(_ level: AIOpponentLevel) {
        guard selectedAILevel != level else {
            return
        }

        selectedAILevel = level
        userDefaults.set(level.rawValue, forKey: aiLevelKey)

        if gameMode == .aiBattle {
            startAIBattle()
        }
    }

    func setBattleTarget(_ target: BattleTargetTile) {
        guard selectedBattleTarget != target else {
            return
        }

        selectedBattleTarget = target
        userDefaults.set(target.rawValue, forKey: battleTargetKey)

        if gameMode.isBattle {
            updateBattleStatus()
            syncGameCenterState()
        }
    }

    func setAIOpponentPaused(_ isPaused: Bool) {
        guard isAIOpponentPaused != isPaused else {
            return
        }

        isAIOpponentPaused = isPaused

        if isPaused {
            stopAIOpponentLoop()
        } else if gameMode.isAIBattle && status == .battlePlaying {
            startAIOpponentLoop()
        }
    }

    func isAchievementUnlocked(_ achievement: GameAchievement) -> Bool {
        unlockedAchievementIDs.contains(achievement.rawValue)
    }

    func achievementProgressText(for achievement: GameAchievement) -> String? {
        switch achievement {
        case .roomMatch5Wins:
            "\(min(roomMatchWinCount, 5))/5"
        default:
            nil
        }
    }

    private func startSoloGame() {
        stopAIOpponentLoop()
        isResolvingMove = false
        isOpponentResolvingMove = false
        queuedMoveDirection = nil
        undoUsedThisGame = false
        undoSnapshot = nil
        canUndo = false
        battleWinRecordedThisRound = false
        resetBattleAttackState()
        var random = SystemRandomNumberGenerator()

        withAnimation(.spring(response: 0.14, dampingFraction: 0.84)) {
            board.reset(using: &random)
            score = 0
            updateStatus()
        }

        saveCurrentGame()
        clearAnimationMarkers(afterNanoseconds: 100_000_000)
    }

    private func startAIBattle() {
        stopAIOpponentLoop()
        isResolvingMove = false
        isOpponentResolvingMove = false
        queuedMoveDirection = nil
        undoUsedThisGame = false
        undoSnapshot = nil
        canUndo = false
        battleWinRecordedThisRound = false
        resetBattleAttackState()
        var random = SystemRandomNumberGenerator()

        withAnimation(.spring(response: 0.14, dampingFraction: 0.84)) {
            board.reset(using: &random)
            opponentBoard.reset(using: &random)
            score = 0
            opponentScore = 0
            status = .battlePlaying
        }

        clearAnimationMarkers(afterNanoseconds: 100_000_000)
        clearOpponentAnimationMarkers(afterNanoseconds: 100_000_000)
        if !isAIOpponentPaused {
            startAIOpponentLoop()
        }
    }

    private func startGameCenterBattle() {
        stopAIOpponentLoop()
        isResolvingMove = false
        isOpponentResolvingMove = false
        queuedMoveDirection = nil
        undoUsedThisGame = false
        undoSnapshot = nil
        canUndo = false
        battleWinRecordedThisRound = false
        resetBattleAttackState()
        var random = SystemRandomNumberGenerator()

        withAnimation(.spring(response: 0.14, dampingFraction: 0.84)) {
            board.reset(using: &random)
            opponentBoard = GameBoard()
            score = 0
            opponentScore = 0
            status = .battlePlaying
        }

        clearAnimationMarkers(afterNanoseconds: 100_000_000)
        gameCenterService?.authenticate()
    }

    func move(_ direction: GameDirection) {
        switch gameMode {
        case .solo:
            break
        case .aiBattle:
            moveInAIBattle(direction)
            return
        case .gameCenterBattle:
            moveInGameCenterBattle(direction)
            return
        }

        guard status != .gameOver else {
            return
        }

        if isResolvingMove {
            queuedMoveDirection = direction
            return
        }

        let snapshot = GameSnapshot(board: board, score: score, status: status)
        var nextBoard = board
        let outcome = nextBoard.move(direction)

        guard outcome.changed else {
            updateStatus(for: nextBoard)
            return
        }

        isResolvingMove = true
        if !undoUsedThisGame {
            undoSnapshot = snapshot
        }
        score += outcome.scoreDelta
        updateBestScore()

        withAnimation(.spring(response: 0.10, dampingFraction: 0.86)) {
            board = nextBoard
        }

        recordTileAchievements(on: board)

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 55_000_000)

            withAnimation(.spring(response: 0.08, dampingFraction: 0.70)) {
                board.resolvePendingMerges()
            }

            try? await Task.sleep(nanoseconds: 30_000_000)

            var random = SystemRandomNumberGenerator()

            withAnimation(.spring(response: 0.10, dampingFraction: 0.74)) {
                board.addRandomTile(using: &random)
                updateStatus(allowNoUndoAchievement: true)
            }

            saveCurrentGame()
            clearAnimationMarkers(afterNanoseconds: 90_000_000)
            isResolvingMove = false
            canUndo = !undoUsedThisGame && undoSnapshot != nil
            playQueuedMoveIfNeeded()
        }
    }

    func undoLastMove() {
        guard gameMode == .solo, !isResolvingMove, !undoUsedThisGame, let undoSnapshot else {
            return
        }

        queuedMoveDirection = nil
        undoUsedThisGame = true
        self.undoSnapshot = nil
        canUndo = false

        withAnimation(.spring(response: 0.12, dampingFraction: 0.84)) {
            board = undoSnapshot.board
            score = undoSnapshot.score
            status = undoSnapshot.status
        }

        saveCurrentGame()
    }

    func acknowledgeNeonSkinUnlock() {
        didUnlockNeonSkin = false
    }

    func acknowledgeOverclockSkinUnlock() {
        didUnlockOverclockSkin = false
    }

    func sendBattleAttack() {
        guard canSendBattleAttack,
              let attackValue = battleAttackValue,
              opponentPendingGarbageAttack == nil else {
            return
        }

        scheduleOpponentGarbageAttack(value: attackValue)
        resetPlayerAttackMeter()

        if gameMode == .gameCenterBattle {
            sentAttackID += 1
            sentAttackValue = attackValue
            syncGameCenterState()
        }
    }

    private func moveInAIBattle(_ direction: GameDirection) {
        guard status == .battlePlaying, !isResolvingMove else {
            return
        }

        var nextBoard = board
        let outcome = nextBoard.move(direction)

        guard outcome.changed else {
            updateBattleStatus()
            return
        }

        isResolvingMove = true
        canUndo = false
        score += outcome.scoreDelta
        chargePlayerAttack(by: outcome.scoreDelta)
        updateBestScore()

        withAnimation(.spring(response: 0.10, dampingFraction: 0.86)) {
            board = nextBoard
        }

        recordTileAchievements(on: board)

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 55_000_000)

            withAnimation(.spring(response: 0.08, dampingFraction: 0.70)) {
                board.resolvePendingMerges()
            }
            updateBattleStatus()

            try? await Task.sleep(nanoseconds: 30_000_000)

            var random = SystemRandomNumberGenerator()

            if status == .battlePlaying {
                withAnimation(.spring(response: 0.10, dampingFraction: 0.74)) {
                    board.addRandomTile(using: &random)
                    applyPlayerGarbageAttackIfReady(using: &random)
                    updateBattleStatus()
                }
            }

            clearAnimationMarkers(afterNanoseconds: 90_000_000)

            isResolvingMove = false
        }
    }

    private func playOpponentTurn() async {
        guard gameMode.isAIBattle, status == .battlePlaying, !isOpponentResolvingMove else {
            return
        }

        guard let direction = AIOpponentStrategy.bestDirection(for: opponentBoard, level: aiOpponentLevel) else {
            updateBattleStatus()
            return
        }

        var nextBoard = opponentBoard
        let outcome = nextBoard.move(direction)

        guard outcome.changed else {
            updateBattleStatus()
            return
        }

        isOpponentResolvingMove = true
        opponentScore += outcome.scoreDelta
        chargeOpponentAttack(by: outcome.scoreDelta)

        withAnimation(.spring(response: 0.10, dampingFraction: 0.86)) {
            opponentBoard = nextBoard
        }

        try? await Task.sleep(nanoseconds: 55_000_000)
        guard !Task.isCancelled, gameMode.isAIBattle else {
            isOpponentResolvingMove = false
            return
        }

        withAnimation(.spring(response: 0.08, dampingFraction: 0.70)) {
            opponentBoard.resolvePendingMerges()
        }
        updateBattleStatus()

        try? await Task.sleep(nanoseconds: 30_000_000)
        guard !Task.isCancelled, gameMode.isAIBattle else {
            isOpponentResolvingMove = false
            return
        }

        var random = SystemRandomNumberGenerator()

        if status == .battlePlaying {
            withAnimation(.spring(response: 0.10, dampingFraction: 0.74)) {
                opponentBoard.addRandomTile(using: &random)
                applyOpponentGarbageAttackIfReady(using: &random)
                updateBattleStatus()
            }
        }

        sendAIGarbageAttackIfUseful()
        clearOpponentAnimationMarkers(afterNanoseconds: 90_000_000)
        isOpponentResolvingMove = false
    }

    private func moveInGameCenterBattle(_ direction: GameDirection) {
        guard status == .battlePlaying, !isResolvingMove else {
            return
        }

        var nextBoard = board
        let outcome = nextBoard.move(direction)

        guard outcome.changed else {
            updateBattleStatus()
            syncGameCenterState()
            return
        }

        isResolvingMove = true
        canUndo = false
        score += outcome.scoreDelta
        chargePlayerAttack(by: outcome.scoreDelta)
        updateBestScore()

        withAnimation(.spring(response: 0.10, dampingFraction: 0.86)) {
            board = nextBoard
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 55_000_000)

            withAnimation(.spring(response: 0.08, dampingFraction: 0.70)) {
                board.resolvePendingMerges()
            }
            updateBattleStatus()

            try? await Task.sleep(nanoseconds: 30_000_000)

            var random = SystemRandomNumberGenerator()

            if status == .battlePlaying {
                withAnimation(.spring(response: 0.10, dampingFraction: 0.74)) {
                    board.addRandomTile(using: &random)
                    applyPlayerGarbageAttackIfReady(using: &random)
                    updateBattleStatus()
                }
            }

            syncGameCenterState()
            clearAnimationMarkers(afterNanoseconds: 90_000_000)
            isResolvingMove = false
        }
    }

    func startGameCenterRoomMatch() {
        if gameMode != .gameCenterBattle {
            setGameMode(.gameCenterBattle)
        }

        gameCenterService?.startMatchmaking()
    }

    func receiveGameCenterState(_ state: GameCenterBattleState) {
        guard gameMode == .gameCenterBattle, state.cells.count == GameBoard.cellCount else {
            return
        }

        withAnimation(.spring(response: 0.10, dampingFraction: 0.82)) {
            opponentBoard = GameBoard(cells: state.cells)
            opponentScore = max(0, state.score)
            opponentBattleAttackCharge = max(0, state.attackCharge)
            opponentBattleAttackValue = state.attackValue
            opponentPendingGarbageAttack = state.pendingGarbageAttack
        }

        if state.sentAttackID > lastReceivedAttackID, let attackValue = state.sentAttackValue {
            lastReceivedAttackID = state.sentAttackID
            playerPendingGarbageAttack = PendingGarbageAttack(value: attackValue, movesRemaining: BattleAttackRules.garbageDelayMoves)
        }

        switch state.outcome {
        case .won:
            status = .battleLost
        case .gameOver:
            status = .battleWon
            if !battleWinRecordedThisRound {
                battleWinRecordedThisRound = true
                recordRoomMatchWin()
            }
        case .playing:
            updateBattleStatus()
        }
    }

    func syncGameCenterState() {
        guard gameMode == .gameCenterBattle else {
            return
        }

        gameCenterService?.send(state: makeGameCenterState())
    }

    #if DEBUG
    func prepareBoardBefore2048Clear() {
        isResolvingMove = false
        queuedMoveDirection = nil
        undoUsedThisGame = false
        undoSnapshot = nil
        canUndo = false
        resetBattleAttackState()
        isNeonSkinUnlocked = false
        didUnlockNeonSkin = false
        isOverclockSkinUnlocked = false
        didUnlockOverclockSkin = false
        userDefaults.set(false, forKey: neonSkinUnlockedKey)
        userDefaults.set(false, forKey: overclockSkinUnlockedKey)

        let cells: [Int?] = [
            1024, 1024, nil, nil,
            2, 4, 8, 16,
            nil, nil, nil, nil,
            nil, nil, nil, nil
        ]

        withAnimation(.spring(response: 0.14, dampingFraction: 0.84)) {
            board = GameBoard(cells: cells)
            if gameMode != .solo {
                var random = SystemRandomNumberGenerator()
                opponentBoard = gameMode.isAIBattle ? GameBoard() : opponentBoard
                if gameMode.isAIBattle {
                    opponentBoard.reset(using: &random)
                }
                opponentScore = 0
            }
            score = 0
            status = gameMode == .solo ? .playing : .battlePlaying
        }

        if gameMode == .solo {
            saveCurrentGame()
        } else {
            syncGameCenterState()
        }
        clearAnimationMarkers(afterNanoseconds: 100_000_000)
        if gameMode.isAIBattle {
            clearOpponentAnimationMarkers(afterNanoseconds: 100_000_000)
        }
    }
    #endif

    private func playQueuedMoveIfNeeded() {
        guard let direction = queuedMoveDirection else {
            return
        }

        queuedMoveDirection = nil
        move(direction)
    }

    private func updateBestScore() {
        guard score > bestScore else {
            return
        }

        bestScore = score
        userDefaults.set(bestScore, forKey: bestScoreKey)
    }

    private func updateBattleStatus() {
        let nextStatus: GameStatus

        recordTileAchievements(on: board)

        if board.hasTile(atLeast: selectedBattleTarget.rawValue) {
            nextStatus = .battleWon
        } else if opponentBoard.hasTile(atLeast: selectedBattleTarget.rawValue) {
            nextStatus = .battleLost
        } else if !board.canMove {
            nextStatus = .battleLost
        } else if !opponentBoard.canMove {
            nextStatus = .battleWon
        } else {
            nextStatus = .battlePlaying
        }

        status = nextStatus

        guard nextStatus == .battleWon, !battleWinRecordedThisRound else {
            return
        }

        battleWinRecordedThisRound = true
        unlockOverclockSkinIfNeeded()

        if gameMode == .aiBattle, selectedAILevel == .level4 {
            unlockAchievement(.aiLevel4Victory)
        } else if gameMode == .gameCenterBattle {
            recordRoomMatchWin()
        }
    }

    private var aiOpponentLevel: AIOpponentLevel {
        selectedAILevel
    }

    private func resetBattleAttackState() {
        battleAttackCharge = 0
        battleAttackValue = nil
        opponentBattleAttackCharge = 0
        opponentBattleAttackValue = nil
        playerPendingGarbageAttack = nil
        opponentPendingGarbageAttack = nil
        sentAttackValue = nil
    }

    private func resetPlayerAttackMeter() {
        battleAttackCharge = 0
        battleAttackValue = nil
    }

    private func resetOpponentAttackMeter() {
        opponentBattleAttackCharge = 0
        opponentBattleAttackValue = nil
    }

    private func chargePlayerAttack(by scoreDelta: Int) {
        guard scoreDelta > 0 else {
            return
        }

        battleAttackCharge = BattleAttackRules.cappedCharge(battleAttackCharge + scoreDelta)
        battleAttackValue = BattleAttackRules.tileValue(for: battleAttackCharge)
    }

    private func chargeOpponentAttack(by scoreDelta: Int) {
        guard selectedAILevel.canSendGarbage, scoreDelta > 0 else {
            return
        }

        opponentBattleAttackCharge = BattleAttackRules.cappedCharge(opponentBattleAttackCharge + scoreDelta)
        opponentBattleAttackValue = BattleAttackRules.tileValue(for: opponentBattleAttackCharge)
    }

    private func scheduleOpponentGarbageAttack(value: Int) {
        opponentPendingGarbageAttack = PendingGarbageAttack(
            value: value,
            movesRemaining: BattleAttackRules.garbageDelayMoves
        )
    }

    private func schedulePlayerGarbageAttack(value: Int) {
        playerPendingGarbageAttack = PendingGarbageAttack(
            value: value,
            movesRemaining: BattleAttackRules.garbageDelayMoves
        )
    }

    private func applyPlayerGarbageAttackIfReady<R: RandomNumberGenerator>(using random: inout R) {
        guard let pendingAttack = advancedPendingAttack(playerPendingGarbageAttack) else {
            return
        }

        if pendingAttack.movesRemaining <= 0 {
            if board.addRandomTile(value: pendingAttack.value, using: &random) {
                playerPendingGarbageAttack = nil
            } else {
                playerPendingGarbageAttack = pendingAttack
            }
        } else {
            playerPendingGarbageAttack = pendingAttack
        }
    }

    private func applyOpponentGarbageAttackIfReady<R: RandomNumberGenerator>(using random: inout R) {
        guard let pendingAttack = advancedPendingAttack(opponentPendingGarbageAttack) else {
            return
        }

        if pendingAttack.movesRemaining <= 0 {
            if opponentBoard.addRandomTile(value: pendingAttack.value, using: &random) {
                opponentPendingGarbageAttack = nil
            } else {
                opponentPendingGarbageAttack = pendingAttack
            }
        } else {
            opponentPendingGarbageAttack = pendingAttack
        }
    }

    private func advancedPendingAttack(_ pendingAttack: PendingGarbageAttack?) -> PendingGarbageAttack? {
        guard var pendingAttack else {
            return nil
        }

        pendingAttack.movesRemaining -= 1
        return pendingAttack
    }

    private func sendAIGarbageAttackIfUseful() {
        guard selectedAILevel.canSendGarbage,
              status == .battlePlaying,
              let attackValue = opponentBattleAttackValue,
              playerPendingGarbageAttack == nil else {
            return
        }

        let shouldSend: Bool

        switch selectedAILevel {
        case .level1, .level2:
            shouldSend = false
        case .level3:
            shouldSend = attackValue >= BattleAttackRules.maxTileValue
                || (attackValue >= 32 && board.emptyIndices.count <= 3)
        case .level4:
            shouldSend = attackValue >= BattleAttackRules.maxTileValue
                || board.emptyIndices.count <= 4
                || (attackValue >= 16 && opponentBoard.emptyIndices.count >= 4)
        }

        guard shouldSend else {
            return
        }

        schedulePlayerGarbageAttack(value: attackValue)
        resetOpponentAttackMeter()
    }

    private func startAIOpponentLoop() {
        opponentLoopTask?.cancel()
        opponentLoopTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let delay: UInt64 = self?.selectedAILevel == .level4 ? 850_000_000 : 1_000_000_000
                try? await Task.sleep(nanoseconds: delay)

                guard let self, !Task.isCancelled, self.gameMode.isAIBattle else {
                    return
                }

                guard self.status == .battlePlaying else {
                    continue
                }

                await self.playOpponentTurn()
            }
        }
    }

    private func stopAIOpponentLoop() {
        opponentLoopTask?.cancel()
        opponentLoopTask = nil
        isOpponentResolvingMove = false
    }

    private func makeGameCenterState() -> GameCenterBattleState {
        let outcome: GameCenterBattleOutcome

        if board.hasTile(atLeast: selectedBattleTarget.rawValue) {
            outcome = .won
        } else if !board.canMove {
            outcome = .gameOver
        } else {
            outcome = .playing
        }

        return GameCenterBattleState(
            cells: board.cells,
            score: score,
            outcome: outcome,
            attackCharge: battleAttackCharge,
            attackValue: battleAttackValue,
            pendingGarbageAttack: playerPendingGarbageAttack,
            sentAttackID: sentAttackID,
            sentAttackValue: sentAttackValue
        )
    }

    private func updateStatus(for board: GameBoard? = nil, allowUnlockCelebration: Bool = true) {
        updateStatus(for: board, allowUnlockCelebration: allowUnlockCelebration, allowNoUndoAchievement: false)
    }

    private func updateStatus(
        for board: GameBoard? = nil,
        allowUnlockCelebration: Bool = true,
        allowNoUndoAchievement: Bool
    ) {
        let targetBoard = board ?? self.board
        recordTileAchievements(on: targetBoard)

        if !targetBoard.canMove {
            status = .gameOver
        } else if targetBoard.hasWon {
            status = .won
            unlockNeonSkinIfNeeded(allowCelebration: allowUnlockCelebration)
            if allowNoUndoAchievement && !undoUsedThisGame {
                unlockAchievement(.noUndo2048)
            }
        } else {
            status = .playing
        }
    }

    private func recordTileAchievements(on board: GameBoard) {
        if board.hasTile(atLeast: 1024) {
            unlockAchievement(.tile1024)
        }

        if board.hasTile(atLeast: 2048) {
            unlockAchievement(.tile2048)
        }

        if board.hasTile(atLeast: 4096) {
            unlockAchievement(.tile4096)
        }
    }

    private func recordRoomMatchWin() {
        roomMatchWinCount += 1
        userDefaults.set(roomMatchWinCount, forKey: roomMatchWinCountKey)

        if roomMatchWinCount >= 5 {
            unlockAchievement(.roomMatch5Wins)
        }
    }

    private func unlockAchievement(_ achievement: GameAchievement) {
        guard !unlockedAchievementIDs.contains(achievement.rawValue) else {
            return
        }

        unlockedAchievementIDs.insert(achievement.rawValue)
        userDefaults.set(Array(unlockedAchievementIDs).sorted(), forKey: unlockedAchievementsKey)
    }

    private func unlockNeonSkinIfNeeded(allowCelebration: Bool) {
        guard !isNeonSkinUnlocked else {
            return
        }

        isNeonSkinUnlocked = true
        userDefaults.set(true, forKey: neonSkinUnlockedKey)

        if allowCelebration {
            didUnlockNeonSkin = true
        }
    }

    private func unlockOverclockSkinIfNeeded() {
        guard gameMode == .aiBattle,
              selectedAILevel == .level4,
              !isOverclockSkinUnlocked else {
            return
        }

        isOverclockSkinUnlocked = true
        userDefaults.set(true, forKey: overclockSkinUnlockedKey)
        didUnlockOverclockSkin = true
    }

    private func restoreSavedGame() -> Bool {
        guard let data = userDefaults.data(forKey: savedGameKey),
              let savedGame = try? JSONDecoder().decode(SavedGame.self, from: data),
              savedGame.cells.count == GameBoard.cellCount else {
            return false
        }

        board = GameBoard(cells: savedGame.cells)
        score = max(0, savedGame.score)
        undoUsedThisGame = false
        undoSnapshot = nil
        canUndo = false
        updateStatus(allowUnlockCelebration: false)
        updateBestScore()
        return true
    }

    private func saveCurrentGame() {
        guard gameMode == .solo else {
            return
        }

        let savedGame = SavedGame(cells: board.cells, score: score)

        guard let data = try? JSONEncoder().encode(savedGame) else {
            return
        }

        userDefaults.set(data, forKey: savedGameKey)
    }

    private func clearAnimationMarkers(afterNanoseconds delay: UInt64) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: delay)

            withAnimation(.easeOut(duration: 0.08)) {
                board.clearAnimationMarkers()
            }
        }
    }

    private func clearOpponentAnimationMarkers(afterNanoseconds delay: UInt64) {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: delay)

            withAnimation(.easeOut(duration: 0.08)) {
                opponentBoard.clearAnimationMarkers()
            }
        }
    }
}

private struct GameSnapshot {
    let board: GameBoard
    let score: Int
    let status: GameStatus
}

private struct SavedGame: Codable {
    let cells: [Int?]
    let score: Int
}

struct PendingGarbageAttack: Codable, Equatable {
    let value: Int
    var movesRemaining: Int
}

enum BattleTargetTile: Int, CaseIterable, Identifiable {
    case tile1024 = 1024
    case tile2048 = 2048

    var id: Int { rawValue }

    var displayName: String {
        "\(rawValue)"
    }

    var subtitle: String {
        switch self {
        case .tile1024:
            "Short battle"
        case .tile2048:
            "Full race"
        }
    }
}

enum BattleAttackRules {
    static let garbageDelayMoves = 3
    static let maxTileValue = 64

    private static let thresholds: [(tileValue: Int, score: Int)] = [
        (8, 128),
        (16, 256),
        (32, 512),
        (64, 1024)
    ]

    static var maxCharge: Int {
        thresholds.last?.score ?? 0
    }

    static func tileValue(for charge: Int) -> Int? {
        thresholds.last { charge >= $0.score }?.tileValue
    }

    static func nextTileValue(for charge: Int) -> Int {
        thresholds.first { charge < $0.score }?.tileValue ?? maxTileValue
    }

    static func nextThreshold(for charge: Int) -> Int {
        thresholds.first { charge < $0.score }?.score ?? maxCharge
    }

    static func cappedCharge(_ charge: Int) -> Int {
        min(max(charge, 0), maxCharge)
    }
}

enum GameStatus {
    case playing
    case won
    case gameOver
    case battlePlaying
    case battleWon
    case battleLost

    var title: String {
        switch self {
        case .playing:
            "Ready"
        case .won:
            "2048 Cleared"
        case .gameOver:
            "Game Over"
        case .battlePlaying:
            "AI Battle"
        case .battleWon:
            "Victory"
        case .battleLost:
            "Defeat"
        }
    }

    var message: String {
        switch self {
        case .playing:
            "Swipe to play"
        case .won:
            "Aim for 4096"
        case .gameOver:
            "Try again"
        case .battlePlaying:
            "Charge attacks, reach 2048"
        case .battleWon:
            "Battle complete"
        case .battleLost:
            "Try another battle"
        }
    }

    var systemImageName: String {
        switch self {
        case .playing:
            "arrow.up.and.down.and.arrow.left.and.right"
        case .won:
            "sparkles"
        case .gameOver:
            "flag.checkered"
        case .battlePlaying:
            "person.2.fill"
        case .battleWon:
            "trophy.fill"
        case .battleLost:
            "xmark.octagon.fill"
        }
    }
}

enum GameMode: String, CaseIterable, Identifiable {
    case solo
    case aiBattle
    case gameCenterBattle

    var id: String { rawValue }

    var isBattle: Bool {
        switch self {
        case .solo:
            false
        case .aiBattle, .gameCenterBattle:
            true
        }
    }

    var isAIBattle: Bool {
        switch self {
        case .aiBattle:
            true
        case .solo, .gameCenterBattle:
            false
        }
    }

    var displayName: String {
        switch self {
        case .solo:
            "Single"
        case .aiBattle:
            "AI Battle"
        case .gameCenterBattle:
            "Room Match"
        }
    }

    var subtitle: String {
        switch self {
        case .solo:
            "Classic 2048"
        case .aiBattle:
            "Choose Level 1-4"
        case .gameCenterBattle:
            "Game Center match"
        }
    }

    var systemImageName: String {
        switch self {
        case .solo:
            "square.grid.2x2.fill"
        case .aiBattle:
            "cpu.fill"
        case .gameCenterBattle:
            "person.2.fill"
        }
    }
}
