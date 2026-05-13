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
    @Published private(set) var gameMode: GameMode = .solo
    @Published private(set) var opponentBoard = GameBoard()
    @Published private(set) var opponentScore = 0

    private let bestScoreKey = "bestScore"
    private let savedGameKey = "savedGame"
    private let neonSkinUnlockedKey = "neonSkinUnlocked"
    private let gameModeKey = "selectedGameMode"
    private let userDefaults: UserDefaults
    private var isResolvingMove = false
    private var queuedMoveDirection: GameDirection?
    private var undoUsedThisGame = false
    private var undoSnapshot: GameSnapshot?

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.bestScore = userDefaults.integer(forKey: bestScoreKey)
        self.isNeonSkinUnlocked = userDefaults.bool(forKey: neonSkinUnlockedKey)
        self.gameMode = GameMode(rawValue: userDefaults.string(forKey: gameModeKey) ?? "") ?? .solo

        if gameMode == .aiBattle {
            startAIBattle()
        } else if !restoreSavedGame() {
            newGame()
        }
    }

    func newGame() {
        switch gameMode {
        case .solo:
            startSoloGame()
        case .aiBattle:
            startAIBattle()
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
            if !restoreSavedGame() {
                startSoloGame()
            }
        case .aiBattle:
            startAIBattle()
        }
    }

    private func startSoloGame() {
        isResolvingMove = false
        queuedMoveDirection = nil
        undoUsedThisGame = false
        undoSnapshot = nil
        canUndo = false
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
        isResolvingMove = false
        queuedMoveDirection = nil
        undoUsedThisGame = false
        undoSnapshot = nil
        canUndo = false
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
    }

    func move(_ direction: GameDirection) {
        guard gameMode == .solo else {
            moveInAIBattle(direction)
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

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 55_000_000)

            withAnimation(.spring(response: 0.08, dampingFraction: 0.70)) {
                board.resolvePendingMerges()
            }

            try? await Task.sleep(nanoseconds: 30_000_000)

            var random = SystemRandomNumberGenerator()

            withAnimation(.spring(response: 0.10, dampingFraction: 0.74)) {
                board.addRandomTile(using: &random)
                updateStatus()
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
                    updateBattleStatus()
                }
            }

            clearAnimationMarkers(afterNanoseconds: 90_000_000)

            if status == .battlePlaying {
                await playOpponentTurn()
            }

            isResolvingMove = false
        }
    }

    private func playOpponentTurn() async {
        let directions = GameDirection.allCases.shuffled()

        for direction in directions {
            var nextBoard = opponentBoard
            let outcome = nextBoard.move(direction)

            guard outcome.changed else {
                continue
            }

            opponentScore += outcome.scoreDelta

            withAnimation(.spring(response: 0.10, dampingFraction: 0.86)) {
                opponentBoard = nextBoard
            }

            try? await Task.sleep(nanoseconds: 55_000_000)

            withAnimation(.spring(response: 0.08, dampingFraction: 0.70)) {
                opponentBoard.resolvePendingMerges()
            }
            updateBattleStatus()

            try? await Task.sleep(nanoseconds: 30_000_000)

            var random = SystemRandomNumberGenerator()

            if status == .battlePlaying {
                withAnimation(.spring(response: 0.10, dampingFraction: 0.74)) {
                    opponentBoard.addRandomTile(using: &random)
                    updateBattleStatus()
                }
            }

            clearOpponentAnimationMarkers(afterNanoseconds: 90_000_000)
            return
        }

        updateBattleStatus()
    }

    #if DEBUG
    func prepareBoardBefore2048Clear() {
        isResolvingMove = false
        queuedMoveDirection = nil
        undoUsedThisGame = false
        undoSnapshot = nil
        canUndo = false
        isNeonSkinUnlocked = false
        didUnlockNeonSkin = false
        userDefaults.set(false, forKey: neonSkinUnlockedKey)

        let cells: [Int?] = [
            1024, 1024, nil, nil,
            2, 4, 8, 16,
            nil, nil, nil, nil,
            nil, nil, nil, nil
        ]

        withAnimation(.spring(response: 0.14, dampingFraction: 0.84)) {
            board = GameBoard(cells: cells)
            if gameMode == .aiBattle {
                var random = SystemRandomNumberGenerator()
                opponentBoard.reset(using: &random)
                opponentScore = 0
            }
            score = 0
            status = gameMode == .aiBattle ? .battlePlaying : .playing
        }

        saveCurrentGame()
        clearAnimationMarkers(afterNanoseconds: 100_000_000)
        if gameMode == .aiBattle {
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
        if board.hasWon {
            status = .battleWon
            unlockNeonSkinIfNeeded(allowCelebration: true)
        } else if opponentBoard.hasWon {
            status = .battleLost
        } else if !board.canMove {
            status = .battleLost
        } else if !opponentBoard.canMove {
            status = .battleWon
        } else {
            status = .battlePlaying
        }
    }

    private func updateStatus(for board: GameBoard? = nil, allowUnlockCelebration: Bool = true) {
        let targetBoard = board ?? self.board

        if !targetBoard.canMove {
            status = .gameOver
        } else if targetBoard.hasWon {
            status = .won
            unlockNeonSkinIfNeeded(allowCelebration: allowUnlockCelebration)
        } else {
            status = .playing
        }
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
            "Reach 2048 first"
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

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .solo:
            "Solo"
        case .aiBattle:
            "AI Battle"
        }
    }

    var subtitle: String {
        switch self {
        case .solo:
            "Classic 2048"
        case .aiBattle:
            "Race to 2048"
        }
    }

    var systemImageName: String {
        switch self {
        case .solo:
            "square.grid.2x2.fill"
        case .aiBattle:
            "person.2.fill"
        }
    }
}
