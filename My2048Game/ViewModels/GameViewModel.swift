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

    private let bestScoreKey = "bestScore"
    private let savedGameKey = "savedGame"
    private let userDefaults: UserDefaults
    private var isResolvingMove = false
    private var queuedMoveDirection: GameDirection?
    private var undoUsedThisGame = false
    private var undoSnapshot: GameSnapshot?

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.bestScore = userDefaults.integer(forKey: bestScoreKey)

        if !restoreSavedGame() {
            newGame()
        }
    }

    func newGame() {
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

    func move(_ direction: GameDirection) {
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
        guard !isResolvingMove, !undoUsedThisGame, let undoSnapshot else {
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

    private func updateStatus(for board: GameBoard? = nil) {
        let targetBoard = board ?? self.board

        if !targetBoard.canMove {
            status = .gameOver
        } else if targetBoard.hasWon {
            status = .won
        } else {
            status = .playing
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
        updateStatus()
        updateBestScore()
        return true
    }

    private func saveCurrentGame() {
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

    var title: String {
        switch self {
        case .playing:
            "Ready"
        case .won:
            "2048"
        case .gameOver:
            "Game Over"
        }
    }

    var message: String {
        switch self {
        case .playing:
            "Swipe to play"
        case .won:
            "Great move"
        case .gameOver:
            "Try again"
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
        }
    }
}
