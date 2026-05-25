import Combine
import SwiftUI

struct GameScreen: View {
    @ObservedObject var viewModel: GameViewModel
    @ObservedObject var gameCenterService: GameCenterBattleService
    @AppStorage("selectedGameSkin") private var selectedSkinRawValue = GameSkin.classic.rawValue
    @State private var isShowingRestartConfirmation = false
    @State private var isShowingSettings = false
    @State private var isShowingAILevelSelection = false
    @State private var isShowingNeonUnlock = false
    @State private var isShowingOverclockUnlock = false
    @State private var isShowingBattleVictory = false
    @State private var isShowingBattleDefeat = false

    private var selectedSkin: GameSkin {
        let storedSkin = GameSkin(rawValue: selectedSkinRawValue) ?? .classic

        if storedSkin == .neon, !viewModel.isNeonSkinUnlocked {
            return .classic
        }

        if storedSkin == .overclock, !viewModel.isOverclockSkinUnlocked {
            return .classic
        }

        return storedSkin
    }

    private var opponentTitle: String {
        switch viewModel.gameMode {
        case .solo:
            "OPPONENT"
        case .aiBattle:
            "AI \(viewModel.selectedAILevel.displayName.uppercased())"
        case .gameCenterBattle:
            gameCenterService.opponentDisplayName.uppercased()
        }
    }

    private var opponentIconName: String {
        switch viewModel.gameMode {
        case .aiBattle:
            viewModel.selectedAILevel.canSendGarbage ? "brain.head.profile" : "cpu.fill"
        default:
            "person.fill"
        }
    }

    var body: some View {
        ZStack {
            GameTheme.background(for: selectedSkin)
                .ignoresSafeArea()

            ScreenBackgroundView(skin: selectedSkin)
                .ignoresSafeArea()

            VStack(spacing: viewModel.gameMode.isBattle ? 12 : 16) {
                header
                if viewModel.gameMode.isBattle {
                    BattleScoreStrip(
                        playerScore: viewModel.score,
                        opponentScore: viewModel.opponentScore,
                        opponentTitle: viewModel.gameMode.isAIBattle ? "AI" : "RIVAL",
                        playerRank: viewModel.isRankLabelVisible ? viewModel.currentRank : nil,
                        skin: selectedSkin
                    )
                    OpponentPreviewView(
                        title: opponentTitle,
                        iconName: opponentIconName,
                        board: viewModel.opponentBoard,
                        status: viewModel.status,
                        skin: selectedSkin,
                        onSelectAILevel: viewModel.gameMode.isAIBattle ? {
                            viewModel.setAIOpponentPaused(true)
                            isShowingAILevelSelection = true
                        } : nil
                    )
                } else {
                    scoreRow
                }
                if viewModel.gameMode == .solo {
                    StatusBannerView(status: viewModel.status, skin: selectedSkin)
                }
                GameBoardView(tiles: viewModel.board.tiles, skin: selectedSkin)
                    .highPriorityGesture(swipeGesture)
                    .layoutPriority(viewModel.gameMode.isBattle ? 1 : 0)
                if viewModel.gameMode.isBattle {
                    BattleAttackControlView(
                        charge: viewModel.battleAttackCharge,
                        attackValue: viewModel.battleAttackValue,
                        incomingAttack: viewModel.playerPendingGarbageAttack,
                        opponentIncomingAttack: viewModel.opponentPendingGarbageAttack,
                        canSend: viewModel.canSendBattleAttack,
                        skin: selectedSkin
                    ) {
                        viewModel.sendBattleAttack()
                    }
                } else {
                    UndoMoveButton(
                        skin: selectedSkin,
                        canUndo: viewModel.canUndo
                    ) {
                        viewModel.undoLastMove()
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 26)
            .padding(.bottom, 18)
            .frame(maxWidth: 430)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            activeOverlays
        }
        .alert("Start New Game?", isPresented: $isShowingRestartConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("New Game", role: .destructive) {
                viewModel.newGame()
            }
        } message: {
            Text("Your current board will be reset.")
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(
                selectedGameMode: viewModel.gameMode,
                selectedBattleTarget: viewModel.selectedBattleTarget,
                selectedSkin: selectedSkin,
                isNeonSkinUnlocked: viewModel.isNeonSkinUnlocked,
                isOverclockSkinUnlocked: viewModel.isOverclockSkinUnlocked,
                rank: viewModel.currentRank,
                rankPoints: viewModel.rankPoints,
                unlockedAchievementCount: viewModel.unlockedAchievementCount,
                unlockedAchievementIDs: viewModel.unlockedAchievementIDs,
                roomMatchWinCount: viewModel.roomMatchWinCount,
                isRankLabelVisible: viewModel.isRankLabelVisible,
                gameCenterConnectionState: gameCenterService.connectionState,
                onSelectGameMode: selectGameModeFromSettings,
                onSelectBattleTarget: viewModel.setBattleTarget,
                onSelectSkin: selectSkin,
                onSetRankLabelVisible: { isVisible in
                    viewModel.isRankLabelVisible = isVisible
                },
                onStartGameCenterMatch: {
                    viewModel.startGameCenterRoomMatch()
                },
                onRestart: {
                    isShowingSettings = false
                    isShowingRestartConfirmation = true
                },
                onPrepare2048Debug: {
                    #if DEBUG
                    isShowingSettings = false
                    viewModel.prepareBoardBefore2048Clear()
                    #endif
                }
            )
        }
        .sheet(isPresented: $isShowingAILevelSelection) {
            AILevelSelectionView(
                selectedLevel: viewModel.selectedAILevel,
                skin: selectedSkin,
                onSelectLevel: { level in
                    viewModel.setAILevel(level)
                    isShowingAILevelSelection = false
                },
                onDismiss: {
                    isShowingAILevelSelection = false
                }
            )
            .onAppear {
                viewModel.setAIOpponentPaused(true)
            }
            .onDisappear {
                viewModel.setAIOpponentPaused(false)
            }
        }
        .sheet(item: Binding(
            get: { gameCenterService.authenticationViewController },
            set: { newValue in
                if newValue == nil {
                    gameCenterService.dismissAuthenticationViewController()
                }
            }
        )) { box in
            GameCenterAuthenticationSheet(box: box)
        }
        .sheet(isPresented: $gameCenterService.isShowingMatchmaker) {
            GameCenterMatchmakerSheet(service: gameCenterService)
        }
        .onAppear {
            normalizeLockedSkinSelection()
        }
        .onChange(of: selectedSkinRawValue) { _, _ in
            normalizeLockedSkinSelection()
        }
        .onChange(of: viewModel.isNeonSkinUnlocked) { _, isUnlocked in
            if !isUnlocked {
                normalizeLockedSkinSelection()
            }
        }
        .onChange(of: viewModel.isOverclockSkinUnlocked) { _, isUnlocked in
            if !isUnlocked {
                normalizeLockedSkinSelection()
            }
        }
        .onChange(of: viewModel.didUnlockNeonSkin) { _, didUnlock in
            guard didUnlock else {
                return
            }

            withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                isShowingNeonUnlock = true
            }
        }
        .onChange(of: viewModel.didUnlockOverclockSkin) { _, didUnlock in
            guard didUnlock else {
                return
            }

            withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                isShowingOverclockUnlock = true
            }
        }
        .onChange(of: viewModel.status) { _, status in
            handleStatusChange(status)
        }
        .onChange(of: viewModel.gameMode) { _, mode in
            if !mode.isBattle {
                isShowingBattleVictory = false
                isShowingBattleDefeat = false
            }
        }
        .onReceive(gameCenterService.$latestRemoteState.compactMap { $0 }) { state in
            viewModel.receiveGameCenterState(state)
        }
        .onChange(of: gameCenterService.connectionState) { _, state in
            if case .connected = state {
                viewModel.syncGameCenterState()
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
    }

    private func selectSkin(_ skin: GameSkin) {
        guard isSkinUnlocked(skin) else {
            selectedSkinRawValue = GameSkin.classic.rawValue
            return
        }

        selectedSkinRawValue = skin.rawValue
    }

    private func selectGameModeFromSettings(_ mode: GameMode) {
        if mode == .aiBattle {
            viewModel.setAIOpponentPaused(true)
        } else {
            viewModel.setAIOpponentPaused(false)
        }

        viewModel.setGameMode(mode)

        guard mode == .aiBattle else {
            return
        }

        isShowingSettings = false
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 260_000_000)
            isShowingAILevelSelection = true
        }
    }

    private func normalizeLockedSkinSelection() {
        if selectedSkinRawValue == GameSkin.neon.rawValue, !viewModel.isNeonSkinUnlocked {
            selectedSkinRawValue = GameSkin.classic.rawValue
        }

        if selectedSkinRawValue == GameSkin.overclock.rawValue, !viewModel.isOverclockSkinUnlocked {
            selectedSkinRawValue = GameSkin.classic.rawValue
        }
    }

    private func dismissNeonUnlock() {
        withAnimation(.easeOut(duration: 0.18)) {
            isShowingNeonUnlock = false
        }

        viewModel.acknowledgeNeonSkinUnlock()
    }

    private func dismissOverclockUnlock() {
        withAnimation(.easeOut(duration: 0.18)) {
            isShowingOverclockUnlock = false
        }

        viewModel.acknowledgeOverclockSkinUnlock()
    }

    private func dismissBattleVictory() {
        withAnimation(.easeOut(duration: 0.18)) {
            isShowingBattleVictory = false
        }
    }

    private func dismissBattleDefeat() {
        withAnimation(.easeOut(duration: 0.18)) {
            isShowingBattleDefeat = false
        }
    }

    private func handleStatusChange(_ status: GameStatus) {
        if viewModel.gameMode.isBattle && status == .battleWon {
            isShowingBattleDefeat = false
            withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                isShowingBattleVictory = true
            }
        } else if viewModel.gameMode.isBattle && status == .battleLost {
            isShowingBattleVictory = false
            withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                isShowingBattleDefeat = true
            }
        } else if status == .battlePlaying {
            isShowingBattleVictory = false
            isShowingBattleDefeat = false
        }
    }

    private func isSkinUnlocked(_ skin: GameSkin) -> Bool {
        switch skin {
        case .classic:
            true
        case .neon:
            viewModel.isNeonSkinUnlocked
        case .overclock:
            viewModel.isOverclockSkinUnlocked
        }
    }

    private var battleVictoryMessage: String {
        if viewModel.didUnlockOverclockSkin {
            return "AI Level 4 defeated. Overclock unlocked."
        }

        return viewModel.gameMode.isAIBattle ? "AI Battle cleared." : "Room Match cleared."
    }

    private var battleDefeatMessage: String {
        viewModel.gameMode.isAIBattle ? "AI reached the target first." : "Rival reached the target first."
    }

    @ViewBuilder
    private var activeOverlays: some View {
        if isShowingNeonUnlock {
            SkinUnlockOverlay(unlockedSkin: .neon) {
                dismissNeonUnlock()
            } openSettings: {
                dismissNeonUnlock()
                isShowingSettings = true
            }
            .transition(.scale(scale: 0.92).combined(with: .opacity))
            .zIndex(10)
        }

        if isShowingOverclockUnlock {
            SkinUnlockOverlay(unlockedSkin: .overclock) {
                dismissOverclockUnlock()
            } openSettings: {
                dismissOverclockUnlock()
                isShowingSettings = true
            }
            .transition(.scale(scale: 0.92).combined(with: .opacity))
            .zIndex(11)
        }

        if isShowingBattleVictory {
            BattleResultOverlay(
                title: "Victory",
                message: battleVictoryMessage,
                iconName: "trophy.fill",
                color: GameTheme.achievement(for: selectedSkin),
                skin: selectedSkin
            ) {
                dismissBattleVictory()
            }
            .transition(.scale(scale: 0.92).combined(with: .opacity))
            .zIndex(10)
        }

        if isShowingBattleDefeat {
            BattleResultOverlay(
                title: "Defeat",
                message: battleDefeatMessage,
                iconName: "xmark.octagon.fill",
                color: GameTheme.danger(for: selectedSkin),
                skin: selectedSkin
            ) {
                dismissBattleDefeat()
            }
            .transition(.scale(scale: 0.92).combined(with: .opacity))
            .zIndex(10)
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height

                guard abs(horizontal) > 12 || abs(vertical) > 12 else {
                    return
                }

                if abs(horizontal) > abs(vertical) {
                    viewModel.move(horizontal > 0 ? .right : .left)
                } else {
                    viewModel.move(vertical > 0 ? .down : .up)
                }
            }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Color.clear
                .frame(width: 50, height: 50)

            Spacer(minLength: 0)

            GameTitleView(skin: selectedSkin)

            Spacer(minLength: 0)

            IconGameButton(
                systemImageName: "gearshape.fill",
                accessibilityLabel: "Settings",
                color: GameTheme.primaryAction(for: selectedSkin),
                skin: selectedSkin
            ) {
                isShowingSettings = true
            }
        }
    }

    private var scoreRow: some View {
        HStack(spacing: 14) {
            ScoreCard(
                title: "SCORE",
                value: viewModel.score,
                accent: GameTheme.primaryAction(for: selectedSkin),
                skin: selectedSkin
            )
            ScoreCard(
                title: "BEST",
                value: viewModel.bestScore,
                accent: GameTheme.secondaryAction(for: selectedSkin),
                skin: selectedSkin
            )
        }
    }
}

private struct ScreenBackgroundView: View {
    let skin: GameSkin

    var body: some View {
        ZStack {
            switch skin {
            case .classic:
                EmptyView()
            case .neon:
                RadialGradient(
                    colors: [GameTheme.secondaryAction(for: skin).opacity(0.30), .clear],
                    center: .topLeading,
                    startRadius: 16,
                    endRadius: 280
                )

                RadialGradient(
                    colors: [GameTheme.primaryAction(for: skin).opacity(0.24), .clear],
                    center: .bottomTrailing,
                    startRadius: 20,
                    endRadius: 320
                )

                VStack {
                    Spacer()

                    CyberFrameLine()
                        .stroke(
                            GameTheme.boardStroke(for: skin),
                            style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round)
                        )
                        .frame(height: 90)
                        .opacity(0.58)
                        .padding(.horizontal, 18)
                        .padding(.bottom, 18)
                        .shadow(color: GameTheme.primaryAction(for: skin).opacity(0.26), radius: 10, x: 0, y: 0)
                }
            case .overclock:
                RadialGradient(
                    colors: [GameTheme.primaryAction(for: skin).opacity(0.34), .clear],
                    center: .topTrailing,
                    startRadius: 14,
                    endRadius: 300
                )

                RadialGradient(
                    colors: [GameTheme.secondaryAction(for: skin).opacity(0.22), .clear],
                    center: .bottomLeading,
                    startRadius: 24,
                    endRadius: 340
                )

                VStack(spacing: 0) {
                    OverclockTraceLine()
                        .stroke(
                            GameTheme.primaryAction(for: skin).opacity(0.82),
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .square, lineJoin: .miter)
                        )
                        .frame(height: 86)
                        .padding(.horizontal, 16)
                        .padding(.top, 18)
                        .shadow(color: GameTheme.primaryAction(for: skin).opacity(0.42), radius: 12, x: 0, y: 0)

                    Spacer()

                    OverclockTraceLine()
                        .stroke(
                            GameTheme.secondaryAction(for: skin).opacity(0.66),
                            style: StrokeStyle(lineWidth: 1.4, lineCap: .square, lineJoin: .miter)
                        )
                        .scaleEffect(x: -1, y: -1)
                        .frame(height: 82)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 20)
                        .shadow(color: GameTheme.secondaryAction(for: skin).opacity(0.32), radius: 12, x: 0, y: 0)
                }
            }
        }
    }
}

private struct CyberFrameLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let midY = rect.midY
        let inset: CGFloat = 22

        path.move(to: CGPoint(x: rect.minX + inset, y: midY - 24))
        path.addLine(to: CGPoint(x: rect.minX + 58, y: rect.maxY - 10))
        path.addLine(to: CGPoint(x: rect.maxX - 58, y: rect.maxY - 10))
        path.addLine(to: CGPoint(x: rect.maxX - inset, y: midY - 24))

        return path
    }
}

private struct OverclockTraceLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let y = rect.midY

        path.move(to: CGPoint(x: rect.minX + 8, y: y + 20))
        path.addLine(to: CGPoint(x: rect.minX + 54, y: y + 20))
        path.addLine(to: CGPoint(x: rect.minX + 78, y: y - 8))
        path.addLine(to: CGPoint(x: rect.midX - 42, y: y - 8))
        path.addLine(to: CGPoint(x: rect.midX - 18, y: y - 28))
        path.addLine(to: CGPoint(x: rect.midX + 36, y: y - 28))
        path.addLine(to: CGPoint(x: rect.midX + 54, y: y - 8))
        path.addLine(to: CGPoint(x: rect.maxX - 80, y: y - 8))
        path.addLine(to: CGPoint(x: rect.maxX - 54, y: y + 20))
        path.addLine(to: CGPoint(x: rect.maxX - 8, y: y + 20))

        path.move(to: CGPoint(x: rect.minX + 28, y: y - 24))
        path.addLine(to: CGPoint(x: rect.minX + 64, y: y - 24))

        path.move(to: CGPoint(x: rect.maxX - 64, y: y + 34))
        path.addLine(to: CGPoint(x: rect.maxX - 28, y: y + 34))

        return path
    }
}

private struct GameTitleView: View {
    let skin: GameSkin

    var body: some View {
        Text("2048")
            .font(GameFonts.title(size: 62, skin: skin))
            .foregroundStyle(GameTheme.titleGradient(for: skin))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .shadow(color: GameTheme.secondaryAction(for: skin).opacity(min(0.95, 0.90 * GameTheme.glowStrength(for: skin))), radius: skin == .overclock ? 8 : 12, x: 0, y: 0)
            .shadow(color: GameTheme.primaryAction(for: skin).opacity(min(0.80, 0.55 * GameTheme.glowStrength(for: skin))), radius: skin == .overclock ? 24 : 18, x: 0, y: 0)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    let selectedGameMode: GameMode
    let selectedBattleTarget: BattleTargetTile
    let selectedSkin: GameSkin
    let isNeonSkinUnlocked: Bool
    let isOverclockSkinUnlocked: Bool
    let rank: PlayerRank
    let rankPoints: Int
    let unlockedAchievementCount: Int
    let unlockedAchievementIDs: Set<String>
    let roomMatchWinCount: Int
    let isRankLabelVisible: Bool
    let gameCenterConnectionState: GameCenterConnectionState
    let onSelectGameMode: (GameMode) -> Void
    let onSelectBattleTarget: (BattleTargetTile) -> Void
    let onSelectSkin: (GameSkin) -> Void
    let onSetRankLabelVisible: (Bool) -> Void
    let onStartGameCenterMatch: () -> Void
    let onRestart: () -> Void
    let onPrepare2048Debug: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Mode")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(GameTheme.mutedInk(for: selectedSkin))

                    VStack(spacing: 10) {
                        ForEach(GameMode.allCases) { mode in
                            GameModeOptionButton(
                                mode: mode,
                                selectedMode: selectedGameMode,
                                skin: selectedSkin
                            ) {
                                onSelectGameMode(mode)
                            }
                        }
                    }
                }

                if selectedGameMode.isBattle {
                    BattleTargetSettingsPanel(
                        selectedTarget: selectedBattleTarget,
                        skin: selectedSkin,
                        onSelectTarget: onSelectBattleTarget
                    )
                }

                if selectedGameMode == .gameCenterBattle {
                    GameCenterSettingsPanel(
                        state: gameCenterConnectionState,
                        skin: selectedSkin,
                        onStartMatch: onStartGameCenterMatch
                    )
                }

                Divider()
                    .overlay(GameTheme.mutedInk(for: selectedSkin).opacity(0.18))

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: rank.systemImageName)
                            .font(.system(size: 17, weight: .black))
                            .foregroundStyle(GameTheme.achievement(for: selectedSkin))
                            .frame(width: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(rank.rawValue)
                                .font(GameFonts.text(size: 17, weight: .black, skin: selectedSkin))
                                .foregroundStyle(GameTheme.ink(for: selectedSkin))

                            Text("\(rankPoints) Point")
                                .font(GameFonts.text(size: 12, weight: .semibold, skin: selectedSkin))
                                .foregroundStyle(GameTheme.mutedInk(for: selectedSkin))
                                .monospacedDigit()
                        }

                        Spacer(minLength: 0)

                        Toggle("", isOn: Binding(
                            get: { isRankLabelVisible },
                            set: onSetRankLabelVisible
                        ))
                        .labelsHidden()
                        .tint(GameTheme.primaryAction(for: selectedSkin))
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 58)
                    .background(GameTheme.surface(for: selectedSkin))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(GameTheme.achievement(for: selectedSkin).opacity(GameTheme.isNeon(selectedSkin) ? 0.42 : 0.16), lineWidth: 1.2)
                    }

                    NavigationLink {
                        AchievementsView(
                            rank: rank,
                            rankPoints: rankPoints,
                            unlockedAchievementCount: unlockedAchievementCount,
                            unlockedAchievementIDs: unlockedAchievementIDs,
                            roomMatchWinCount: roomMatchWinCount,
                            skin: selectedSkin
                        )
                    } label: {
                        SettingsNavigationRow(
                            title: "Achievements",
                            subtitle: "\(unlockedAchievementCount)/\(GameAchievement.allCases.count) unlocked",
                            iconName: "list.star",
                            skin: selectedSkin
                        )
                    }
                    .buttonStyle(.plain)
                }

                Divider()
                    .overlay(GameTheme.mutedInk(for: selectedSkin).opacity(0.18))

                NavigationLink {
                    SkinSettingsView(
                        selectedSkin: selectedSkin,
                        isNeonSkinUnlocked: isNeonSkinUnlocked,
                        isOverclockSkinUnlocked: isOverclockSkinUnlocked,
                        onSelectSkin: onSelectSkin
                    )
                } label: {
                    SettingsNavigationRow(
                        title: "Skin",
                        subtitle: selectedSkin.displayName,
                        iconName: selectedSkin.settingsIconName,
                        skin: selectedSkin
                    )
                }
                .buttonStyle(.plain)

                Divider()
                    .overlay(GameTheme.mutedInk(for: selectedSkin).opacity(0.18))

                Button {
                    onRestart()
                } label: {
                    Label("Restart Game", systemImage: "arrow.clockwise")
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                }
                .buttonStyle(SettingsActionButtonStyle(color: GameTheme.danger(for: selectedSkin), skin: selectedSkin))

                #if DEBUG
                Divider()
                    .overlay(GameTheme.mutedInk(for: selectedSkin).opacity(0.18))

                VStack(alignment: .leading, spacing: 10) {
                    Text("Debug")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(GameTheme.mutedInk(for: selectedSkin))

                    Button {
                        onPrepare2048Debug()
                    } label: {
                        Label("2048直前盤面にする", systemImage: "hammer.fill")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(SettingsActionButtonStyle(color: GameTheme.secondaryAction(for: selectedSkin), skin: selectedSkin))
                }
                #endif

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .background(GameTheme.background(for: selectedSkin).ignoresSafeArea())
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Settings")
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .foregroundStyle(GameTheme.ink(for: selectedSkin))
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(GameTheme.primaryAction(for: selectedSkin))
                }
            }
            .toolbarBackground(GameTheme.background(for: selectedSkin), for: .navigationBar)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}

private struct AILevelSelectionView: View {
    let selectedLevel: AIOpponentLevel
    let skin: GameSkin
    let onSelectLevel: (AIOpponentLevel) -> Void
    let onDismiss: () -> Void

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("AI Battle")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(GameTheme.ink(for: skin))

                    Text("Choose the level to fight.")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(GameTheme.mutedInk(for: skin))
                }

                AILevelSettingsPanel(
                    selectedLevel: selectedLevel,
                    skin: skin,
                    onSelectLevel: onSelectLevel
                )

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .background(GameTheme.background(for: skin).ignoresSafeArea())
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("AI Battle")
                        .font(.system(size: 17, weight: .black, design: .rounded))
                        .foregroundStyle(GameTheme.ink(for: skin))
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        onDismiss()
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(GameTheme.primaryAction(for: skin))
                }
            }
            .toolbarBackground(GameTheme.background(for: skin), for: .navigationBar)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct UndoMoveButton: View {
    let skin: GameSkin
    let canUndo: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("一手戻る", systemImage: "arrow.uturn.backward")
                .font(.system(size: 16, weight: .black, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 48)
        }
        .buttonStyle(BoardActionButtonStyle(color: GameTheme.secondaryAction(for: skin), skin: skin))
        .disabled(!canUndo)
        .accessibilityHint(canUndo ? "Undo the previous move" : "Undo is unavailable")
    }
}

private struct BoardActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    let color: Color
    let skin: GameSkin

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? color : GameTheme.mutedInk(for: skin).opacity(0.58))
            .background(GameTheme.surface(for: skin).opacity(isEnabled ? 0.96 : 0.54))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(
                        isEnabled ? color.opacity(GameTheme.isNeon(skin) ? 0.78 : 0.34) : GameTheme.mutedInk(for: skin).opacity(0.18),
                        lineWidth: 1.2
                    )
            }
            .shadow(color: color.opacity(isEnabled && GameTheme.isNeon(skin) ? 0.20 : 0), radius: 10, x: 0, y: 0)
            .scaleEffect(configuration.isPressed && isEnabled ? 0.98 : 1)
    }
}

private struct GameModeOptionButton: View {
    let mode: GameMode
    let selectedMode: GameMode
    let skin: GameSkin
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: mode.systemImageName)
                    .font(.system(size: 18, weight: .black))
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(mode.displayName)
                        .font(.system(size: 17, weight: .black, design: .rounded))

                    Text(mode.subtitle)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(GameTheme.mutedInk(for: skin))
                }

                Spacer(minLength: 0)

                Image(systemName: mode == selectedMode ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16, weight: .black))
            }
            .foregroundStyle(mode == selectedMode ? .white : GameTheme.ink(for: skin))
            .padding(.horizontal, 14)
            .frame(height: 64)
            .background(mode == selectedMode ? GameTheme.primaryAction(for: skin).opacity(GameTheme.isNeon(skin) ? 0.70 : 0.92) : GameTheme.surface(for: skin))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(
                        mode == selectedMode ? GameTheme.primaryAction(for: skin).opacity(GameTheme.isNeon(skin) ? 0.82 : 0.24) : GameTheme.mutedInk(for: skin).opacity(0.18),
                        lineWidth: 1.2
                    )
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(mode == selectedMode ? .isSelected : [])
    }
}

private struct AILevelSettingsPanel: View {
    let selectedLevel: AIOpponentLevel
    let skin: GameSkin
    let onSelectLevel: (AIOpponentLevel) -> Void
    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("AI Level")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(GameTheme.mutedInk(for: skin))

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(AIOpponentLevel.allCases) { level in
                    Button {
                        onSelectLevel(level)
                    } label: {
                        VStack(spacing: 3) {
                            Text(level.displayName.replacingOccurrences(of: "Level ", with: "Lv."))
                                .font(.system(size: 14, weight: .black, design: .rounded))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                    }
                    .buttonStyle(
                        AILevelButtonStyle(
                            isSelected: level == selectedLevel,
                            color: level == .level4 ? GameTheme.secondaryAction(for: skin) : GameTheme.primaryAction(for: skin),
                            skin: skin
                        )
                    )
                    .accessibilityAddTraits(level == selectedLevel ? .isSelected : [])
                }
            }
        }
        .padding(12)
        .background(GameTheme.surface(for: skin))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.primaryAction(for: skin).opacity(GameTheme.isNeon(skin) ? 0.44 : 0.14), lineWidth: 1)
        }
    }
}

private struct BattleTargetSettingsPanel: View {
    let selectedTarget: BattleTargetTile
    let skin: GameSkin
    let onSelectTarget: (BattleTargetTile) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Battle Goal")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(GameTheme.mutedInk(for: skin))

            HStack(spacing: 8) {
                ForEach(BattleTargetTile.allCases) { target in
                    Button {
                        onSelectTarget(target)
                    } label: {
                        VStack(spacing: 3) {
                            Text(target.displayName)
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .lineLimit(1)

                            Text(target.subtitle)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                    }
                    .buttonStyle(
                        AILevelButtonStyle(
                            isSelected: target == selectedTarget,
                            color: GameTheme.secondaryAction(for: skin),
                            skin: skin
                        )
                    )
                    .accessibilityAddTraits(target == selectedTarget ? .isSelected : [])
                }
            }
        }
        .padding(12)
        .background(GameTheme.surface(for: skin))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.secondaryAction(for: skin).opacity(GameTheme.isNeon(skin) ? 0.44 : 0.14), lineWidth: 1)
        }
    }
}

private struct AILevelButtonStyle: ButtonStyle {
    let isSelected: Bool
    let color: Color
    let skin: GameSkin

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isSelected ? .white : GameTheme.ink(for: skin))
            .background(isSelected ? color.opacity(configuration.isPressed ? 0.74 : 0.92) : GameTheme.surfaceRaised(for: skin).opacity(0.76))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isSelected ? color.opacity(0.60) : GameTheme.mutedInk(for: skin).opacity(0.16), lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

private struct GameCenterSettingsPanel: View {
    let state: GameCenterConnectionState
    let skin: GameSkin
    let onStartMatch: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(GameTheme.primaryAction(for: skin))
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(state.title)
                        .font(.system(size: 16, weight: .black, design: .rounded))
                        .foregroundStyle(GameTheme.ink(for: skin))

                    Text(state.message)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(GameTheme.mutedInk(for: skin))
                        .lineLimit(2)
                        .minimumScaleFactor(0.76)
                }

                Spacer(minLength: 0)
            }

            Button {
                onStartMatch()
            } label: {
                Label("Start Room Match", systemImage: "person.2.fill")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
            }
            .buttonStyle(SettingsActionButtonStyle(color: GameTheme.primaryAction(for: skin), skin: skin))
            .disabled(state == .matching)
        }
        .padding(12)
        .background(GameTheme.surface(for: skin))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.primaryAction(for: skin).opacity(GameTheme.isNeon(skin) ? 0.52 : 0.16), lineWidth: 1)
        }
    }
}

private struct SettingsNavigationRow: View {
    let title: String
    let subtitle: String
    let iconName: String
    let skin: GameSkin

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.system(size: 18, weight: .black))
                .foregroundStyle(GameTheme.primaryAction(for: skin))
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(GameTheme.ink(for: skin))

                Text(subtitle)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(GameTheme.mutedInk(for: skin))
            }

            Spacer(minLength: 0)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .black))
                .foregroundStyle(GameTheme.mutedInk(for: skin))
        }
        .padding(.horizontal, 14)
        .frame(height: 58)
        .background(GameTheme.surface(for: skin))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.mutedInk(for: skin).opacity(0.16), lineWidth: 1.2)
        }
    }
}

private struct SkinSettingsView: View {
    let selectedSkin: GameSkin
    let isNeonSkinUnlocked: Bool
    let isOverclockSkinUnlocked: Bool
    let onSelectSkin: (GameSkin) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Skin")
                .font(.system(size: 14, weight: .black, design: .rounded))
                .foregroundStyle(GameTheme.mutedInk(for: selectedSkin))

            VStack(spacing: 10) {
                SkinOptionButton(
                    skin: .classic,
                    selectedSkin: selectedSkin,
                    isUnlocked: true
                ) {
                    onSelectSkin(.classic)
                }

                SkinOptionButton(
                    skin: .neon,
                    selectedSkin: selectedSkin,
                    isUnlocked: isNeonSkinUnlocked
                ) {
                    onSelectSkin(.neon)
                }

                SkinOptionButton(
                    skin: .overclock,
                    selectedSkin: selectedSkin,
                    isUnlocked: isOverclockSkinUnlocked
                ) {
                    onSelectSkin(.overclock)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .background(GameTheme.background(for: selectedSkin).ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Skin")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(GameTheme.ink(for: selectedSkin))
            }
        }
        .toolbarBackground(GameTheme.background(for: selectedSkin), for: .navigationBar)
    }
}

private struct AchievementsView: View {
    let rank: PlayerRank
    let rankPoints: Int
    let unlockedAchievementCount: Int
    let unlockedAchievementIDs: Set<String>
    let roomMatchWinCount: Int
    let skin: GameSkin

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                RankSummaryPanel(
                    rank: rank,
                    rankPoints: rankPoints,
                    unlockedAchievementCount: unlockedAchievementCount,
                    skin: skin
                )

                VStack(spacing: 10) {
                    ForEach(GameAchievement.allCases) { achievement in
                        AchievementRow(
                            achievement: achievement,
                            isUnlocked: unlockedAchievementIDs.contains(achievement.rawValue),
                            progressText: progressText(for: achievement),
                            skin: skin
                        )
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 28)
        }
        .background(GameTheme.background(for: skin).ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Achievements")
                    .font(GameFonts.text(size: 17, weight: .black, skin: skin))
                    .foregroundStyle(GameTheme.ink(for: skin))
            }
        }
        .toolbarBackground(GameTheme.background(for: skin), for: .navigationBar)
    }

    private func progressText(for achievement: GameAchievement) -> String? {
        switch achievement {
        case .roomMatch5Wins:
            "\(min(roomMatchWinCount, 5))/5"
        default:
            nil
        }
    }
}

private struct RankSummaryPanel: View {
    let rank: PlayerRank
    let rankPoints: Int
    let unlockedAchievementCount: Int
    let skin: GameSkin

    private var nextRank: PlayerRank? {
        PlayerRank.nextRank(after: rank)
    }

    private var progressValue: Double {
        guard let nextRank else {
            return 1
        }

        let currentBase = rank.minimumPoints
        let nextBase = nextRank.minimumPoints
        let earned = max(0, rankPoints - currentBase)
        return min(1, Double(earned) / Double(max(1, nextBase - currentBase)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: rank.systemImageName)
                    .font(.system(size: 24, weight: .black))
                    .foregroundStyle(GameTheme.achievement(for: skin))
                    .frame(width: 42, height: 42)
                    .background(GameTheme.achievement(for: skin).opacity(GameTheme.isNeon(skin) ? 0.14 : 0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(rank.rawValue)
                        .font(GameFonts.text(size: 22, weight: .black, skin: skin))
                        .foregroundStyle(GameTheme.titleGradient(for: skin))

                    Text("\(rankPoints) Point / \(unlockedAchievementCount) Achievements")
                        .font(GameFonts.text(size: 12, weight: .bold, skin: skin))
                        .foregroundStyle(GameTheme.mutedInk(for: skin))
                        .monospacedDigit()
                }

                Spacer(minLength: 0)
            }

            ProgressView(value: progressValue)
                .tint(GameTheme.achievement(for: skin))
                .scaleEffect(x: 1, y: 0.78, anchor: .center)

            Text(nextRankText)
                .font(GameFonts.text(size: 12, weight: .bold, skin: skin))
                .foregroundStyle(GameTheme.mutedInk(for: skin))
        }
        .padding(14)
        .background(GameTheme.surface(for: skin))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.achievement(for: skin).opacity(GameTheme.isNeon(skin) ? 0.46 : 0.16), lineWidth: 1.2)
        }
    }

    private var nextRankText: String {
        guard let nextRank else {
            return "Champion rank reached"
        }

        let remaining = max(0, nextRank.minimumPoints - rankPoints)
        return "\(remaining) Point to \(nextRank.rawValue)"
    }
}

private struct AchievementRow: View {
    let achievement: GameAchievement
    let isUnlocked: Bool
    let progressText: String?
    let skin: GameSkin

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isUnlocked ? achievement.iconName : "lock.fill")
                .font(.system(size: 17, weight: .black))
                .foregroundStyle(iconColor)
                .frame(width: 34, height: 34)
                .background(iconColor.opacity(isUnlocked ? 0.14 : 0.08))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(achievement.title)
                    .font(GameFonts.text(size: 15, weight: .black, skin: skin))
                    .foregroundStyle(isUnlocked ? GameTheme.ink(for: skin) : GameTheme.mutedInk(for: skin))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(achievement.detail)
                    .font(GameFonts.text(size: 11, weight: .semibold, skin: skin))
                    .foregroundStyle(GameTheme.mutedInk(for: skin))
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
            }

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 4) {
                Text("+\(achievement.points)")
                    .font(GameFonts.text(size: 13, weight: .black, skin: skin))
                    .foregroundStyle(isUnlocked ? GameTheme.achievement(for: skin) : GameTheme.mutedInk(for: skin))
                    .monospacedDigit()

                if let progressText {
                    Text(progressText)
                        .font(GameFonts.text(size: 10, weight: .black, skin: skin))
                        .foregroundStyle(GameTheme.mutedInk(for: skin))
                        .monospacedDigit()
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 70)
        .background(GameTheme.surface(for: skin).opacity(isUnlocked ? 1 : 0.62))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(iconColor.opacity(isUnlocked ? (GameTheme.isNeon(skin) ? 0.46 : 0.20) : 0.12), lineWidth: 1)
        }
    }

    private var iconColor: Color {
        isUnlocked ? GameTheme.achievement(for: skin) : GameTheme.mutedInk(for: skin)
    }
}

private struct SkinOptionButton: View {
    let skin: GameSkin
    let selectedSkin: GameSkin
    let isUnlocked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .black))
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(skin.displayName)
                        .font(.system(size: 17, weight: .black, design: .rounded))

                    Text(subtitle)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(GameTheme.mutedInk(for: selectedSkin))
                }

                Spacer(minLength: 0)

                Image(systemName: trailingIconName)
                    .font(.system(size: 16, weight: .black))
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, 14)
            .frame(height: 64)
            .background(backgroundColor)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(borderColor, lineWidth: 1.2)
            }
        }
        .buttonStyle(.plain)
        .disabled(!isUnlocked)
        .accessibilityAddTraits(skin == selectedSkin ? .isSelected : [])
    }

    private var iconName: String {
        isUnlocked ? skin.settingsIconName : "lock.fill"
    }

    private var trailingIconName: String {
        if !isUnlocked {
            return "lock.fill"
        }

        return skin == selectedSkin ? "checkmark.circle.fill" : "circle"
    }

    private var subtitle: String {
        switch skin {
        case .classic:
            "Default look"
        case .neon:
            isUnlocked ? "Unlocked" : "Clear 2048 to unlock"
        case .overclock:
            isUnlocked ? "AI Lv. 4 defeated" : "Defeat AI Lv. 4 to unlock"
        }
    }

    private var foregroundColor: Color {
        if !isUnlocked {
            return GameTheme.mutedInk(for: selectedSkin).opacity(0.72)
        }

        return skin == selectedSkin ? .white : GameTheme.ink(for: selectedSkin)
    }

    private var backgroundColor: Color {
        if skin == selectedSkin {
            return GameTheme.primaryAction(for: selectedSkin).opacity(GameTheme.isNeon(selectedSkin) ? 0.70 : 0.92)
        }

        return GameTheme.surface(for: selectedSkin)
    }

    private var borderColor: Color {
        if skin == selectedSkin {
            return GameTheme.primaryAction(for: selectedSkin).opacity(GameTheme.isNeon(selectedSkin) ? 0.82 : 0.24)
        }

        return GameTheme.mutedInk(for: selectedSkin).opacity(0.18)
    }
}

private struct SettingsActionButtonStyle: ButtonStyle {
    let color: Color
    let skin: GameSkin

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .background(color.opacity(configuration.isPressed ? 0.78 : 0.92))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: color.opacity(GameTheme.isNeon(skin) ? 0.22 : 0.08), radius: 10, x: 0, y: 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

private struct SkinUnlockOverlay: View {
    let unlockedSkin: GameSkin
    let onDismiss: () -> Void
    let openSettings: () -> Void

    @State private var isPulsing = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.58)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(GameTheme.primaryAction(for: unlockedSkin).opacity(0.18))
                        .frame(width: 96, height: 96)
                        .scaleEffect(isPulsing ? 1.14 : 0.92)
                        .shadow(color: GameTheme.primaryAction(for: unlockedSkin).opacity(0.75), radius: isPulsing ? 26 : 12)

                    Image(systemName: unlockedSkin.settingsIconName)
                        .font(.system(size: 42, weight: .black))
                        .foregroundStyle(GameTheme.secondaryAction(for: unlockedSkin))
                        .shadow(color: GameTheme.secondaryAction(for: unlockedSkin).opacity(0.9), radius: 14)
                }

                VStack(spacing: 6) {
                    Text("\(unlockedSkin.displayName) Skin Unlocked")
                        .font(GameFonts.text(size: 28, weight: .black, skin: unlockedSkin))
                        .foregroundStyle(GameTheme.titleGradient(for: unlockedSkin))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(unlockMessage)
                        .font(GameFonts.text(size: 15, weight: .bold, skin: unlockedSkin))
                        .foregroundStyle(GameTheme.mutedInk(for: unlockedSkin))
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 10) {
                    Button {
                        onDismiss()
                    } label: {
                        Text("Continue")
                            .font(GameFonts.text(size: 15, weight: .black, skin: unlockedSkin))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                    }
                    .buttonStyle(SettingsActionButtonStyle(color: GameTheme.surfaceRaised(for: unlockedSkin), skin: unlockedSkin))

                    Button {
                        openSettings()
                    } label: {
                        Text("Open Settings")
                            .font(GameFonts.text(size: 15, weight: .black, skin: unlockedSkin))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                    }
                    .buttonStyle(SettingsActionButtonStyle(color: GameTheme.primaryAction(for: unlockedSkin), skin: unlockedSkin))
                }
            }
            .padding(22)
            .frame(maxWidth: 360)
            .background(GameTheme.surface(for: unlockedSkin))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(GameTheme.boardStroke(for: unlockedSkin), lineWidth: 1.5)
            }
            .shadow(color: GameTheme.secondaryAction(for: unlockedSkin).opacity(0.36), radius: 24, x: -8, y: -4)
            .shadow(color: GameTheme.primaryAction(for: unlockedSkin).opacity(0.28), radius: 24, x: 8, y: 4)
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.92).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }

    private var unlockMessage: String {
        switch unlockedSkin {
        case .classic:
            "Default look ready."
        case .neon:
            "2048 cleared. Aim for 4096."
        case .overclock:
            "AI Level 4 defeated. Push past the limit."
        }
    }
}

private struct BattleResultOverlay: View {
    let title: String
    let message: String
    let iconName: String
    let color: Color
    let skin: GameSkin
    let onDismiss: () -> Void

    @State private var isPulsing = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.54)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.18))
                        .frame(width: 96, height: 96)
                        .scaleEffect(isPulsing ? 1.14 : 0.92)
                        .shadow(color: color.opacity(0.62), radius: isPulsing ? 26 : 12)

                    Image(systemName: iconName)
                        .font(.system(size: 42, weight: .black))
                        .foregroundStyle(color)
                        .shadow(color: color.opacity(0.70), radius: 14)
                }

                VStack(spacing: 6) {
                    Text(title)
                        .font(GameFonts.text(size: 34, weight: .black, skin: skin))
                        .foregroundStyle(GameTheme.titleGradient(for: skin))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(message)
                        .font(GameFonts.text(size: 15, weight: .bold, skin: skin))
                        .foregroundStyle(GameTheme.mutedInk(for: skin))
                        .multilineTextAlignment(.center)
                }

                Button {
                    onDismiss()
                } label: {
                    Text("Continue")
                        .font(GameFonts.text(size: 15, weight: .black, skin: skin))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .buttonStyle(SettingsActionButtonStyle(color: color, skin: skin))
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(GameTheme.surface(for: skin))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(color.opacity(GameTheme.isNeon(skin) ? 0.80 : 0.24), lineWidth: 1.5)
            }
            .shadow(color: color.opacity(GameTheme.isNeon(skin) ? 0.32 : 0.14), radius: 24, x: 0, y: 0)
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.92).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}

private struct BattleAttackControlView: View {
    let charge: Int
    let attackValue: Int?
    let incomingAttack: PendingGarbageAttack?
    let opponentIncomingAttack: PendingGarbageAttack?
    let canSend: Bool
    let skin: GameSkin
    let onSend: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            GarbageWarningTray(
                incomingAttack: incomingAttack,
                opponentIncomingAttack: opponentIncomingAttack,
                skin: skin
            )

            HStack(spacing: 10) {
                Image(systemName: chargeIconName)
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(chargeIconColor)
                    .frame(width: 22)
                    .shadow(color: chargeIconColor.opacity(0.28 * GameTheme.glowStrength(for: skin)), radius: 8, x: 0, y: 0)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(attackTitle)
                            .font(GameFonts.text(size: 13, weight: .black, skin: skin))
                            .foregroundStyle(GameTheme.ink(for: skin))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)

                        Spacer(minLength: 0)

                        Text("\(min(charge, BattleAttackRules.nextThreshold(for: charge)))/\(BattleAttackRules.nextThreshold(for: charge))")
                            .font(GameFonts.text(size: 11, weight: .black, skin: skin))
                            .foregroundStyle(GameTheme.mutedInk(for: skin))
                            .lineLimit(1)
                            .monospacedDigit()
                    }

                    ProgressView(value: Double(BattleAttackRules.cappedCharge(charge)), total: Double(BattleAttackRules.maxCharge))
                        .tint(GameTheme.primaryAction(for: skin))
                        .scaleEffect(x: 1, y: 0.72, anchor: .center)
                }

                Button {
                    onSend()
                } label: {
                    Label(sendTitle, systemImage: sendIconName)
                        .labelStyle(.titleAndIcon)
                        .font(GameFonts.text(size: 13, weight: .black, skin: skin))
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                        .frame(width: 106, height: 44)
                }
                .buttonStyle(BoardActionButtonStyle(color: GameTheme.primaryAction(for: skin), skin: skin))
                .disabled(!canSend)
            }
        }
        .padding(10)
        .background(GameTheme.surface(for: skin).opacity(GameTheme.isNeon(skin) ? 0.90 : 0.78))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.primaryAction(for: skin).opacity(GameTheme.isNeon(skin) ? 0.48 : 0.16), lineWidth: 1)
        }
        .shadow(color: GameTheme.primaryAction(for: skin).opacity(skin == .overclock ? 0.20 : 0), radius: 18, x: 0, y: 0)
    }

    private var attackTitle: String {
        if let attackValue {
            switch skin {
            case .classic:
                "Garbage \(attackValue)"
            case .neon:
                "Burst \(attackValue)"
            case .overclock:
                "Surge \(attackValue)"
            }
        } else if skin == .neon {
            "Pulse for \(BattleAttackRules.nextTileValue(for: charge))"
        } else {
            "Charge for \(BattleAttackRules.nextTileValue(for: charge))"
        }
    }

    private var sendTitle: String {
        if let attackValue {
            switch skin {
            case .classic:
                "Send \(attackValue)"
            case .neon:
                "Burst \(attackValue)"
            case .overclock:
                "Zap \(attackValue)"
            }
        } else if skin == .neon {
            "Pulse"
        } else {
            "Charge"
        }
    }

    private var chargeIconName: String {
        switch skin {
        case .classic:
            "bolt.circle.fill"
        case .neon:
            "sparkles"
        case .overclock:
            "bolt.circle.fill"
        }
    }

    private var sendIconName: String {
        switch skin {
        case .classic:
            "paperplane.fill"
        case .neon:
            "sparkles"
        case .overclock:
            "bolt.fill"
        }
    }

    private var chargeIconColor: Color {
        switch skin {
        case .classic, .overclock:
            GameTheme.primaryAction(for: skin)
        case .neon:
            GameTheme.secondaryAction(for: skin)
        }
    }
}

private struct GarbageWarningTray: View {
    let incomingAttack: PendingGarbageAttack?
    let opponentIncomingAttack: PendingGarbageAttack?
    let skin: GameSkin

    var body: some View {
        HStack(spacing: 10) {
            warningSlot(
                title: "YOUR NEXT",
                attack: incomingAttack,
                color: GameTheme.danger(for: skin)
            )

            warningSlot(
                title: "RIVAL NEXT",
                attack: opponentIncomingAttack,
                color: GameTheme.secondaryAction(for: skin)
            )
        }
    }

    private func warningSlot(title: String, attack: PendingGarbageAttack?, color: Color) -> some View {
        HStack(spacing: 8) {
            garbageTile(attack: attack, color: color)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(GameFonts.text(size: 9, weight: .black, skin: skin))
                    .foregroundStyle(GameTheme.mutedInk(for: skin))
                    .lineLimit(1)

                Text(attackText(for: attack))
                    .font(GameFonts.text(size: 12, weight: .black, skin: skin))
                    .foregroundStyle(attack == nil ? GameTheme.mutedInk(for: skin) : color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .frame(height: 46)
        .background(color.opacity(attack == nil ? 0.04 : (GameTheme.isNeon(skin) ? 0.12 : 0.08)))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(color.opacity(attack == nil ? 0.12 : 0.42), lineWidth: 1)
        }
    }

    private func garbageTile(attack: PendingGarbageAttack?, color: Color) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(attack == nil ? GameTheme.surfaceRaised(for: skin).opacity(0.55) : color.opacity(0.92))
            .frame(width: 34, height: 34)
            .overlay {
                if let attack {
                    VStack(spacing: 0) {
                        Text("\(attack.value)")
                            .font(GameFonts.text(size: 13, weight: .black, skin: skin))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .monospacedDigit()

                        Text("\(attack.movesRemaining)")
                            .font(GameFonts.text(size: 9, weight: .black, skin: skin))
                            .foregroundStyle(.white.opacity(0.78))
                            .monospacedDigit()
                    }
                } else {
                    Image(systemName: "minus")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(GameTheme.mutedInk(for: skin).opacity(0.62))
                }
            }
            .shadow(color: color.opacity(attack == nil || !GameTheme.isNeon(skin) ? 0 : 0.26), radius: 8, x: 0, y: 0)
    }

    private func attackText(for attack: PendingGarbageAttack?) -> String {
        guard let attack else {
            return "Clear"
        }

        return "\(attack.value) in \(attack.movesRemaining)"
    }
}

private struct OpponentPreviewView: View {
    let title: String
    let iconName: String
    let board: GameBoard
    let status: GameStatus
    let skin: GameSkin
    let onSelectAILevel: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: iconName)
                    .font(.system(size: 13, weight: .black))
                    .foregroundStyle(GameTheme.secondaryAction(for: skin))

                Text(title)
                    .font(GameFonts.text(size: 12, weight: .black, skin: skin))
                    .foregroundStyle(GameTheme.mutedInk(for: skin))
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)

                Spacer(minLength: 0)

                Text(opponentStateText)
                    .font(GameFonts.text(size: 12, weight: .bold, skin: skin))
                    .foregroundStyle(opponentStateColor)

                if let onSelectAILevel {
                    Button(action: onSelectAILevel) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 12, weight: .black))
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(GameTheme.primaryAction(for: skin))
                    .accessibilityLabel("Choose AI level")
                }
            }

            GameBoardView(
                tiles: board.tiles,
                skin: skin,
                gap: 6,
                boardPadding: 9,
                boardCornerRadius: 8,
                tileCornerRadius: 3,
                tileFontScale: 0.68
            )
            .frame(width: 154, height: 154)
            .frame(maxWidth: .infinity, alignment: .center)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .padding(12)
        .background(GameTheme.surface(for: skin))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.secondaryAction(for: skin).opacity(GameTheme.isNeon(skin) ? 0.50 : 0.16), lineWidth: 1)
        }
    }

    private var opponentStateText: String {
        switch status {
        case .battleWon:
            "Behind"
        case .battleLost:
            "Winner"
        default:
            "Active"
        }
    }

    private var opponentStateColor: Color {
        switch status {
        case .battleWon:
            GameTheme.mutedInk(for: skin)
        case .battleLost:
            GameTheme.danger(for: skin)
        default:
            GameTheme.secondaryAction(for: skin)
        }
    }

}

private struct BattleScoreStrip: View {
    let playerScore: Int
    let opponentScore: Int
    let opponentTitle: String
    let playerRank: PlayerRank?
    let skin: GameSkin

    var body: some View {
        HStack(spacing: 10) {
            scorePill(title: "YOU", value: playerScore, color: GameTheme.primaryAction(for: skin), rank: playerRank)
            scorePill(title: opponentTitle, value: opponentScore, color: GameTheme.secondaryAction(for: skin), rank: nil)
        }
        .padding(6)
        .background(GameTheme.surface(for: skin).opacity(GameTheme.isNeon(skin) ? 0.86 : 0.74))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.boardStroke(for: skin).opacity(GameTheme.isNeon(skin) ? 0.38 : 0.14), lineWidth: 1)
        }
    }

    private func scorePill(title: String, value: Int, color: Color, rank: PlayerRank?) -> some View {
        HStack(spacing: 7) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(GameFonts.text(size: 11, weight: .black, skin: skin))
                    .foregroundStyle(color)
                    .lineLimit(1)

                if let rank {
                    Text(rank.shortLabel)
                        .font(GameFonts.text(size: 7, weight: .black, skin: skin))
                        .foregroundStyle(GameTheme.achievement(for: skin))
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
            }
            .frame(minWidth: 38, alignment: .leading)

            Text(value.formatted())
                .font(GameFonts.text(size: 15, weight: .black, skin: skin))
                .foregroundStyle(GameTheme.ink(for: skin))
                .lineLimit(1)
                .minimumScaleFactor(0.70)
                .monospacedDigit()

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .frame(height: 38)
        .background(color.opacity(GameTheme.isNeon(skin) ? 0.10 : 0.08))
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(color.opacity(GameTheme.isNeon(skin) ? 0.42 : 0.14), lineWidth: 1)
        }
    }
}

struct ScoreCard: View {
    let title: String
    let value: Int
    let accent: Color
    let skin: GameSkin

    var body: some View {
        VStack(spacing: 5) {
            Text(title)
                .font(GameFonts.text(size: 12, weight: .black, skin: skin))
                .foregroundStyle(GameTheme.isNeon(skin) ? accent : .white.opacity(0.72))
            Text(value.formatted())
                .font(GameFonts.text(size: 28, weight: .black, skin: skin))
                .foregroundStyle(GameTheme.isNeon(skin) ? GameTheme.ink(for: skin) : .white)
                .minimumScaleFactor(0.68)
                .lineLimit(1)
                .monospacedDigit()
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
        .frame(height: 74)
        .background(GameTheme.scoreCard(for: skin))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(accent.opacity(GameTheme.isNeon(skin) ? 0.82 : 0.18), lineWidth: 1.3)
        }
        .shadow(color: accent.opacity(GameTheme.isNeon(skin) ? 0.22 : 0.08), radius: 12, x: 0, y: 0)
    }
}

struct StatusBannerView: View {
    let status: GameStatus
    let skin: GameSkin

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: status.systemImageName)
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(statusColor)
                .frame(width: 30, height: 30)
                .background(statusColor.opacity(GameTheme.isNeon(skin) ? 0.14 : 0.18))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(statusColor.opacity(GameTheme.isNeon(skin) ? 0.55 : 0.18), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 1) {
                Text(status.title)
                    .font(GameFonts.text(size: 16, weight: .black, skin: skin))
                    .foregroundStyle(GameTheme.ink(for: skin))
                Text(status.message)
                    .font(GameFonts.text(size: 12, weight: .semibold, skin: skin))
                    .foregroundStyle(GameTheme.mutedInk(for: skin))
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { index in
                    Circle()
                        .fill(index == activeIndicatorIndex ? statusColor : GameTheme.mutedInk(for: skin).opacity(0.20))
                        .frame(width: index == activeIndicatorIndex ? 8 : 6, height: index == activeIndicatorIndex ? 8 : 6)
                        .shadow(color: index == activeIndicatorIndex ? statusColor.opacity(GameTheme.isNeon(skin) ? 0.70 : 0.0) : .clear, radius: 6)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(GameTheme.surface(for: skin))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(statusColor.opacity(GameTheme.isNeon(skin) ? 0.40 : 0.12), lineWidth: 1)
        }
    }

    private var statusColor: Color {
        switch status {
        case .playing, .battlePlaying:
            GameTheme.primaryAction(for: skin)
        case .won, .battleWon:
            GameTheme.achievement(for: skin)
        case .gameOver, .battleLost:
            GameTheme.danger(for: skin)
        }
    }

    private var activeIndicatorIndex: Int {
        switch status {
        case .playing, .battlePlaying:
            1
        case .won, .battleWon:
            2
        case .gameOver, .battleLost:
            3
        }
    }
}

struct GameBoardView: View {
    let tiles: [GameTile]
    let skin: GameSkin
    var gap: CGFloat = 9
    var boardPadding: CGFloat = 12
    var boardCornerRadius: CGFloat = 10
    var tileCornerRadius: CGFloat = 7
    var tileFontScale: CGFloat = 1

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let tileSide = (side - boardPadding * 2 - gap * CGFloat(GameBoard.size - 1)) / CGFloat(GameBoard.size)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: boardCornerRadius, style: .continuous)
                    .fill(GameTheme.board(for: skin))

                ForEach(0..<GameBoard.cellCount, id: \.self) { index in
                    RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
                        .fill(GameTheme.emptyTile(for: skin))
                        .overlay {
                            RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
                                .stroke(Color.white.opacity(GameTheme.isNeon(skin) ? 0.10 : 0.05), lineWidth: 1)
                        }
                        .frame(width: tileSide, height: tileSide)
                        .position(position(forRow: index / GameBoard.size, column: index % GameBoard.size, tileSide: tileSide))
                }

                ForEach(tiles) { tile in
                    GameTileView(
                        tile: tile,
                        skin: skin,
                        cornerRadius: tileCornerRadius,
                        fontScale: tileFontScale
                    )
                        .frame(width: tileSide, height: tileSide)
                        .position(position(forRow: tile.row, column: tile.column, tileSide: tileSide))
                        .zIndex(tile.isMergeSource ? 3 : tile.isMerged ? 2 : 1)
                        .transition(.scale(scale: 0.28).combined(with: .opacity))
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: boardCornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: boardCornerRadius, style: .continuous)
                    .stroke(GameTheme.boardStroke(for: skin), lineWidth: GameTheme.isNeon(skin) ? 2 : 1)
            }
            .shadow(color: GameTheme.secondaryAction(for: skin).opacity(0.30 * GameTheme.glowStrength(for: skin)), radius: skin == .overclock ? 20 : 16, x: -8, y: -4)
            .shadow(color: GameTheme.primaryAction(for: skin).opacity(0.28 * GameTheme.glowStrength(for: skin)), radius: skin == .overclock ? 22 : 16, x: 8, y: 4)
            .shadow(color: Color.black.opacity(GameTheme.isNeon(skin) ? 0 : 0.08), radius: 8, x: 0, y: 4)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func position(forRow row: Int, column: Int, tileSide: CGFloat) -> CGPoint {
        CGPoint(
            x: boardPadding + CGFloat(column) * (tileSide + gap) + tileSide / 2,
            y: boardPadding + CGFloat(row) * (tileSide + gap) + tileSide / 2
        )
    }
}

struct GameTileView: View {
    let tile: GameTile
    let skin: GameSkin
    var cornerRadius: CGFloat = 7
    var fontScale: CGFloat = 1

    var body: some View {
        let glow = GameTheme.tileGlow(for: tile.value, skin: skin)

        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(GameTheme.tileBackground(for: tile.value, skin: skin))

            Text("\(tile.value)")
                .font(GameFonts.tile(size: fontSize(for: tile.value) * fontScale, skin: skin))
                .foregroundStyle(GameTheme.tileForeground(for: tile.value, skin: skin))
                .minimumScaleFactor(0.54)
                .lineLimit(1)
                .padding(.horizontal, 4)
                .shadow(color: glow.opacity(min(0.95, (tile.value >= 32 ? 0.72 : 0.25) * GameTheme.glowStrength(for: skin))), radius: skin == .overclock ? 7 : 5, x: 0, y: 0)
                .monospacedDigit()
        }
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(glow.opacity(min(0.94, (tile.value >= 32 ? 0.78 : 0.26) * GameTheme.glowStrength(for: skin))), lineWidth: tile.value >= 32 && GameTheme.isNeon(skin) ? (skin == .overclock ? 1.7 : 1.4) : 1)
        }
        .scaleEffect(tile.isMerged ? 1.13 : tile.isNew ? 1.04 : 1)
        .opacity(tile.isMergeSource ? 0.92 : 1)
        .shadow(
            color: glow.opacity(min(0.78, (tile.value >= 32 || tile.isMerged ? 0.44 : 0.12) * GameTheme.glowStrength(for: skin))),
            radius: tile.value >= 32 || tile.isMerged ? (skin == .overclock ? 16 : 12) : 4,
            x: 0,
            y: 0
        )
        .shadow(color: Color.black.opacity(GameTheme.isNeon(skin) ? 0 : 0.10), radius: 4, x: 0, y: 2)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private func fontSize(for value: Int) -> CGFloat {
        switch value {
        case 0...64:
            31
        case 128...512:
            27
        default:
            22
        }
    }
}

struct IconGameButton: View {
    let systemImageName: String
    let accessibilityLabel: String
    let color: Color
    let skin: GameSkin
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImageName)
                .font(.system(size: 22, weight: .black))
                .foregroundStyle(color)
                .frame(width: 50, height: 50)
        }
        .buttonStyle(GameIconButtonStyle(color: color, skin: skin))
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.42 : 1)
        .accessibilityLabel(accessibilityLabel)
    }
}

struct GameIconButtonStyle: ButtonStyle {
    let color: Color
    let skin: GameSkin

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(GameTheme.surfaceRaised(for: skin))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(color.opacity(configuration.isPressed ? 1 : (GameTheme.isNeon(skin) ? 0.68 : 0.20)), lineWidth: 1.2)
            }
            .shadow(color: color.opacity(configuration.isPressed ? 0.42 : (GameTheme.isNeon(skin) ? 0.24 : 0.08)), radius: 10, x: 0, y: 0)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

#Preview {
    let gameCenterService = GameCenterBattleService()
    GameScreen(viewModel: GameViewModel(gameCenterService: gameCenterService), gameCenterService: gameCenterService)
}
