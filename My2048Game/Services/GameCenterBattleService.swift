import Combine
import Foundation
import GameKit
import SwiftUI
import UIKit

enum GameCenterConnectionState: Equatable {
    case idle
    case authenticating
    case authenticated
    case unavailable(String)
    case matching
    case connected(String)
    case disconnected(String)

    var title: String {
        switch self {
        case .idle:
            "Game Center"
        case .authenticating:
            "Authenticating"
        case .authenticated:
            "Ready"
        case .unavailable:
            "Unavailable"
        case .matching:
            "Finding Match"
        case .connected:
            "Connected"
        case .disconnected:
            "Disconnected"
        }
    }

    var message: String {
        switch self {
        case .idle:
            "Sign in to start a room match"
        case .authenticating:
            "Waiting for Game Center"
        case .authenticated:
            "Create or join a room match"
        case .unavailable(let reason):
            reason
        case .matching:
            "Waiting for another player"
        case .connected(let name):
            "Playing with \(name)"
        case .disconnected(let reason):
            reason
        }
    }

    var isAuthenticated: Bool {
        switch self {
        case .authenticated, .matching, .connected:
            true
        default:
            false
        }
    }
}

enum GameCenterBattleOutcome: String, Codable {
    case playing
    case won
    case gameOver
}

struct GameCenterBattleState: Codable, Equatable {
    let cells: [Int?]
    let score: Int
    let outcome: GameCenterBattleOutcome
    let attackCharge: Int
    let attackValue: Int?
    let pendingGarbageAttack: PendingGarbageAttack?
    let sentAttackID: Int
    let sentAttackValue: Int?

    init(
        cells: [Int?],
        score: Int,
        outcome: GameCenterBattleOutcome,
        attackCharge: Int = 0,
        attackValue: Int? = nil,
        pendingGarbageAttack: PendingGarbageAttack? = nil,
        sentAttackID: Int = 0,
        sentAttackValue: Int? = nil
    ) {
        self.cells = cells
        self.score = score
        self.outcome = outcome
        self.attackCharge = attackCharge
        self.attackValue = attackValue
        self.pendingGarbageAttack = pendingGarbageAttack
        self.sentAttackID = sentAttackID
        self.sentAttackValue = sentAttackValue
    }

    private enum CodingKeys: String, CodingKey {
        case cells
        case score
        case outcome
        case attackCharge
        case attackValue
        case pendingGarbageAttack
        case sentAttackID
        case sentAttackValue
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        cells = try container.decode([Int?].self, forKey: .cells)
        score = try container.decode(Int.self, forKey: .score)
        outcome = try container.decode(GameCenterBattleOutcome.self, forKey: .outcome)
        attackCharge = try container.decodeIfPresent(Int.self, forKey: .attackCharge) ?? 0
        attackValue = try container.decodeIfPresent(Int.self, forKey: .attackValue)
        pendingGarbageAttack = try container.decodeIfPresent(PendingGarbageAttack.self, forKey: .pendingGarbageAttack)
        sentAttackID = try container.decodeIfPresent(Int.self, forKey: .sentAttackID) ?? 0
        sentAttackValue = try container.decodeIfPresent(Int.self, forKey: .sentAttackValue)
    }
}

struct GameCenterViewControllerBox: Identifiable {
    let id = UUID()
    let viewController: UIViewController
}

@MainActor
final class GameCenterBattleService: NSObject, ObservableObject {
    @Published var connectionState: GameCenterConnectionState = .idle
    @Published var authenticationViewController: GameCenterViewControllerBox?
    @Published var isShowingMatchmaker = false
    @Published var latestRemoteState: GameCenterBattleState?
    @Published var opponentDisplayName = "Opponent"

    private var match: GKMatch?

    func authenticate() {
        guard connectionState != .authenticating else {
            return
        }

        connectionState = .authenticating
        GKLocalPlayer.local.authenticateHandler = { [weak self] viewController, error in
            Task { @MainActor in
                guard let self else {
                    return
                }

                if let viewController {
                    self.authenticationViewController = GameCenterViewControllerBox(viewController: viewController)
                    return
                }

                if let error {
                    self.connectionState = .unavailable(error.localizedDescription)
                    return
                }

                self.connectionState = GKLocalPlayer.local.isAuthenticated ? .authenticated : .unavailable("Game Center sign-in is required")
            }
        }
    }

    func dismissAuthenticationViewController() {
        authenticationViewController = nil
        connectionState = GKLocalPlayer.local.isAuthenticated ? .authenticated : .unavailable("Game Center sign-in is required")
    }

    func makeMatchRequest() -> GKMatchRequest {
        let request = GKMatchRequest()
        request.minPlayers = 2
        request.maxPlayers = 2
        request.inviteMessage = "2048 Nexus room battle"
        return request
    }

    func startMatchmaking() {
        guard GKLocalPlayer.local.isAuthenticated else {
            authenticate()
            return
        }

        connectionState = .matching
        isShowingMatchmaker = true
    }

    func connect(match: GKMatch) {
        self.match = match
        match.delegate = self
        let displayName = match.players.first?.displayName ?? "Opponent"
        opponentDisplayName = displayName
        connectionState = .connected(displayName)
        isShowingMatchmaker = false
    }

    func cancelMatchmaking() {
        isShowingMatchmaker = false
        connectionState = GKLocalPlayer.local.isAuthenticated ? .authenticated : .idle
    }

    func failMatchmaking(_ error: Error) {
        isShowingMatchmaker = false
        connectionState = .unavailable(error.localizedDescription)
    }

    func send(state: GameCenterBattleState) {
        guard let match, !match.players.isEmpty else {
            return
        }

        guard let data = try? JSONEncoder().encode(state) else {
            return
        }

        do {
            try match.sendData(toAllPlayers: data, with: .reliable)
        } catch {
            connectionState = .disconnected(error.localizedDescription)
        }
    }

    private func receive(data: Data, player: GKPlayer) {
        guard let state = try? JSONDecoder().decode(GameCenterBattleState.self, from: data),
              state.cells.count == GameBoard.cellCount else {
            return
        }

        opponentDisplayName = player.displayName
        latestRemoteState = state
    }

    private func updateConnection(for player: GKPlayer, state: GKPlayerConnectionState) {
        switch state {
        case .connected:
            opponentDisplayName = player.displayName
            connectionState = .connected(player.displayName)
        case .disconnected:
            connectionState = .disconnected("\(player.displayName) left the match")
        case .unknown:
            connectionState = .disconnected("Connection state changed")
        @unknown default:
            connectionState = .disconnected("Connection state changed")
        }
    }
}

extension GameCenterBattleService: GKMatchDelegate {
    nonisolated func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        Task { @MainActor in
            self.receive(data: data, player: player)
        }
    }

    nonisolated func match(_ match: GKMatch, didReceive data: Data, forRecipient recipient: GKPlayer, fromRemotePlayer player: GKPlayer) {
        Task { @MainActor in
            self.receive(data: data, player: player)
        }
    }

    nonisolated func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        Task { @MainActor in
            self.updateConnection(for: player, state: state)
        }
    }

    nonisolated func match(_ match: GKMatch, didFailWithError error: Error?) {
        Task { @MainActor in
            self.connectionState = .disconnected(error?.localizedDescription ?? "Match connection failed")
        }
    }
}

struct GameCenterAuthenticationSheet: UIViewControllerRepresentable {
    let box: GameCenterViewControllerBox

    func makeUIViewController(context: Context) -> UIViewController {
        box.viewController
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) { }
}

struct GameCenterMatchmakerSheet: UIViewControllerRepresentable {
    @ObservedObject var service: GameCenterBattleService

    func makeCoordinator() -> Coordinator {
        Coordinator(service: service)
    }

    func makeUIViewController(context: Context) -> GKMatchmakerViewController {
        let viewController = GKMatchmakerViewController(matchRequest: service.makeMatchRequest()) ?? GKMatchmakerViewController()
        viewController.matchmakerDelegate = context.coordinator
        return viewController
    }

    func updateUIViewController(_ uiViewController: GKMatchmakerViewController, context: Context) { }

    final class Coordinator: NSObject, GKMatchmakerViewControllerDelegate {
        private let service: GameCenterBattleService

        init(service: GameCenterBattleService) {
            self.service = service
        }

        func matchmakerViewControllerWasCancelled(_ viewController: GKMatchmakerViewController) {
            Task { @MainActor in
                service.cancelMatchmaking()
            }
        }

        func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFailWithError error: Error) {
            Task { @MainActor in
                service.failMatchmaking(error)
            }
        }

        func matchmakerViewController(_ viewController: GKMatchmakerViewController, didFind match: GKMatch) {
            Task { @MainActor in
                service.connect(match: match)
            }
        }
    }
}
