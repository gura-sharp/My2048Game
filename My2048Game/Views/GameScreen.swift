import SwiftUI

struct GameScreen: View {
    @ObservedObject var viewModel: GameViewModel
    @AppStorage("selectedGameSkin") private var selectedSkinRawValue = GameSkin.classic.rawValue
    @State private var isShowingRestartConfirmation = false
    @State private var isShowingSettings = false
    @State private var isShowingNeonUnlock = false
    @State private var isShowingBattleVictory = false

    private var selectedSkin: GameSkin {
        let storedSkin = GameSkin(rawValue: selectedSkinRawValue) ?? .classic

        if storedSkin == .neon, !viewModel.isNeonSkinUnlocked {
            return .classic
        }

        return storedSkin
    }

    var body: some View {
        ZStack {
            GameTheme.background(for: selectedSkin)
                .ignoresSafeArea()

            ScreenBackgroundView(skin: selectedSkin)
                .ignoresSafeArea()

            VStack(spacing: viewModel.gameMode == .aiBattle ? 12 : 16) {
                header
                if viewModel.gameMode == .aiBattle {
                    BattleScoreStrip(
                        playerScore: viewModel.score,
                        opponentScore: viewModel.opponentScore,
                        skin: selectedSkin
                    )
                    OpponentPreviewView(
                        board: viewModel.opponentBoard,
                        status: viewModel.status,
                        skin: selectedSkin
                    )
                } else {
                    scoreRow
                }
                if viewModel.gameMode == .solo {
                    StatusBannerView(status: viewModel.status, skin: selectedSkin)
                }
                GameBoardView(tiles: viewModel.board.tiles, skin: selectedSkin)
                    .highPriorityGesture(swipeGesture)
                    .layoutPriority(viewModel.gameMode == .aiBattle ? 1 : 0)
                if viewModel.gameMode == .solo {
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

            if isShowingNeonUnlock {
                NeonUnlockOverlay(skin: selectedSkin) {
                    dismissNeonUnlock()
                } openSettings: {
                    dismissNeonUnlock()
                    isShowingSettings = true
                }
                .transition(.scale(scale: 0.92).combined(with: .opacity))
                .zIndex(10)
            }

            if isShowingBattleVictory {
                BattleVictoryOverlay(skin: selectedSkin) {
                    dismissBattleVictory()
                }
                .transition(.scale(scale: 0.92).combined(with: .opacity))
                .zIndex(10)
            }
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
                selectedSkin: selectedSkin,
                isNeonSkinUnlocked: viewModel.isNeonSkinUnlocked,
                onSelectGameMode: viewModel.setGameMode,
                onSelectSkin: selectSkin,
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
        .onChange(of: viewModel.didUnlockNeonSkin) { _, didUnlock in
            guard didUnlock else {
                return
            }

            withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                isShowingNeonUnlock = true
            }
        }
        .onChange(of: viewModel.status) { _, status in
            if viewModel.gameMode == .aiBattle, status == .battleWon {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
                    isShowingBattleVictory = true
                }
            } else if status == .battlePlaying {
                isShowingBattleVictory = false
            }
        }
        .onChange(of: viewModel.gameMode) { _, mode in
            if mode != .aiBattle {
                isShowingBattleVictory = false
            }
        }
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
    }

    private func selectSkin(_ skin: GameSkin) {
        guard skin != .neon || viewModel.isNeonSkinUnlocked else {
            selectedSkinRawValue = GameSkin.classic.rawValue
            return
        }

        selectedSkinRawValue = skin.rawValue
    }

    private func normalizeLockedSkinSelection() {
        if selectedSkinRawValue == GameSkin.neon.rawValue, !viewModel.isNeonSkinUnlocked {
            selectedSkinRawValue = GameSkin.classic.rawValue
        }
    }

    private func dismissNeonUnlock() {
        withAnimation(.easeOut(duration: 0.18)) {
            isShowingNeonUnlock = false
        }

        viewModel.acknowledgeNeonSkinUnlock()
    }

    private func dismissBattleVictory() {
        withAnimation(.easeOut(duration: 0.18)) {
            isShowingBattleVictory = false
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
            if GameTheme.isNeon(skin) {
                RadialGradient(
                    colors: [GameTheme.neonPink.opacity(0.30), .clear],
                    center: .topLeading,
                    startRadius: 16,
                    endRadius: 280
                )

                RadialGradient(
                    colors: [GameTheme.neonCyan.opacity(0.24), .clear],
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
                        .shadow(color: GameTheme.neonCyan.opacity(0.26), radius: 10, x: 0, y: 0)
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

private struct GameTitleView: View {
    let skin: GameSkin

    var body: some View {
        Text("2048")
            .font(.system(size: 62, weight: .black, design: .rounded))
            .foregroundStyle(GameTheme.titleGradient(for: skin))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
            .shadow(color: GameTheme.neonPink.opacity(GameTheme.isNeon(skin) ? 0.90 : 0), radius: 12, x: 0, y: 0)
            .shadow(color: GameTheme.neonCyan.opacity(GameTheme.isNeon(skin) ? 0.55 : 0), radius: 18, x: 0, y: 0)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    let selectedGameMode: GameMode
    let selectedSkin: GameSkin
    let isNeonSkinUnlocked: Bool
    let onSelectGameMode: (GameMode) -> Void
    let onSelectSkin: (GameSkin) -> Void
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

                Divider()
                    .overlay(GameTheme.mutedInk(for: selectedSkin).opacity(0.18))

                VStack(alignment: .leading, spacing: 10) {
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
                    }
                }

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
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(GameTheme.primaryAction(for: selectedSkin))
                }
            }
        }
        .presentationDetents([.large])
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
        switch skin {
        case .classic:
            "square.grid.2x2.fill"
        case .neon:
            isUnlocked ? "sparkles" : "lock.fill"
        }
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

private struct NeonUnlockOverlay: View {
    let skin: GameSkin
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
                        .fill(GameTheme.neonCyan.opacity(0.18))
                        .frame(width: 96, height: 96)
                        .scaleEffect(isPulsing ? 1.14 : 0.92)
                        .shadow(color: GameTheme.neonCyan.opacity(0.75), radius: isPulsing ? 26 : 12)

                    Image(systemName: "sparkles")
                        .font(.system(size: 42, weight: .black))
                        .foregroundStyle(GameTheme.neonPink)
                        .shadow(color: GameTheme.neonPink.opacity(0.9), radius: 14)
                }

                VStack(spacing: 6) {
                    Text("Neon Skin Unlocked")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                        .foregroundStyle(GameTheme.titleGradient(for: .neon))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text("2048 cleared. Aim for 4096.")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(GameTheme.mutedInk(for: .neon))
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 10) {
                    Button {
                        onDismiss()
                    } label: {
                        Text("Continue")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                    }
                    .buttonStyle(SettingsActionButtonStyle(color: GameTheme.surfaceRaised(for: .neon), skin: .neon))

                    Button {
                        openSettings()
                    } label: {
                        Text("Open Settings")
                            .font(.system(size: 15, weight: .black, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                    }
                    .buttonStyle(SettingsActionButtonStyle(color: GameTheme.neonCyan, skin: .neon))
                }
            }
            .padding(22)
            .frame(maxWidth: 360)
            .background(GameTheme.surface(for: .neon))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(GameTheme.boardStroke(for: .neon), lineWidth: 1.5)
            }
            .shadow(color: GameTheme.neonPink.opacity(0.36), radius: 24, x: -8, y: -4)
            .shadow(color: GameTheme.neonCyan.opacity(0.28), radius: 24, x: 8, y: 4)
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.92).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}

private struct BattleVictoryOverlay: View {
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
                        .fill(GameTheme.achievement(for: skin).opacity(0.18))
                        .frame(width: 96, height: 96)
                        .scaleEffect(isPulsing ? 1.14 : 0.92)
                        .shadow(color: GameTheme.achievement(for: skin).opacity(0.62), radius: isPulsing ? 26 : 12)

                    Image(systemName: "trophy.fill")
                        .font(.system(size: 42, weight: .black))
                        .foregroundStyle(GameTheme.achievement(for: skin))
                        .shadow(color: GameTheme.achievement(for: skin).opacity(0.70), radius: 14)
                }

                VStack(spacing: 6) {
                    Text("Victory")
                        .font(.system(size: 34, weight: .black, design: .rounded))
                        .foregroundStyle(GameTheme.titleGradient(for: skin))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text("AI Battle cleared.")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(GameTheme.mutedInk(for: skin))
                        .multilineTextAlignment(.center)
                }

                Button {
                    onDismiss()
                } label: {
                    Text("Continue")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .buttonStyle(SettingsActionButtonStyle(color: GameTheme.achievement(for: skin), skin: skin))
            }
            .padding(22)
            .frame(maxWidth: 340)
            .background(GameTheme.surface(for: skin))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(GameTheme.achievement(for: skin).opacity(GameTheme.isNeon(skin) ? 0.80 : 0.24), lineWidth: 1.5)
            }
            .shadow(color: GameTheme.achievement(for: skin).opacity(GameTheme.isNeon(skin) ? 0.32 : 0.14), radius: 24, x: 0, y: 0)
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.92).repeatForever(autoreverses: true)) {
                isPulsing = true
            }
        }
    }
}

private struct OpponentPreviewView: View {
    let board: GameBoard
    let status: GameStatus
    let skin: GameSkin

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "cpu.fill")
                    .font(.system(size: 13, weight: .black))
                    .foregroundStyle(GameTheme.secondaryAction(for: skin))

                Text("OPPONENT")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(GameTheme.mutedInk(for: skin))

                Spacer(minLength: 0)

                Text(opponentStateText)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(opponentStateColor)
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
    let skin: GameSkin

    var body: some View {
        HStack(spacing: 10) {
            scorePill(title: "YOU", value: playerScore, color: GameTheme.primaryAction(for: skin))
            scorePill(title: "AI", value: opponentScore, color: GameTheme.secondaryAction(for: skin))
        }
        .padding(6)
        .background(GameTheme.surface(for: skin).opacity(GameTheme.isNeon(skin) ? 0.86 : 0.74))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(GameTheme.boardStroke(for: skin).opacity(GameTheme.isNeon(skin) ? 0.38 : 0.14), lineWidth: 1)
        }
    }

    private func scorePill(title: String, value: Int, color: Color) -> some View {
        HStack(spacing: 7) {
            Text(title)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(color)
                .frame(minWidth: 30, alignment: .leading)

            Text(value.formatted())
                .font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundStyle(GameTheme.ink(for: skin))
                .lineLimit(1)
                .minimumScaleFactor(0.70)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .frame(height: 34)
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
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundStyle(GameTheme.isNeon(skin) ? accent : .white.opacity(0.72))
            Text(value.formatted())
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(GameTheme.isNeon(skin) ? GameTheme.ink(for: skin) : .white)
                .minimumScaleFactor(0.68)
                .lineLimit(1)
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
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(GameTheme.ink(for: skin))
                Text(status.message)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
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
            .shadow(color: GameTheme.neonPink.opacity(GameTheme.isNeon(skin) ? 0.30 : 0), radius: 16, x: -8, y: -4)
            .shadow(color: GameTheme.neonCyan.opacity(GameTheme.isNeon(skin) ? 0.28 : 0), radius: 16, x: 8, y: 4)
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
                .font(.system(size: fontSize(for: tile.value) * fontScale, weight: .black, design: .rounded))
                .foregroundStyle(GameTheme.tileForeground(for: tile.value, skin: skin))
                .minimumScaleFactor(0.54)
                .lineLimit(1)
                .padding(.horizontal, 4)
                .shadow(color: glow.opacity(tile.value >= 32 ? 0.72 : 0.25), radius: 5, x: 0, y: 0)
        }
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(glow.opacity(tile.value >= 32 ? 0.78 : 0.26), lineWidth: tile.value >= 32 && GameTheme.isNeon(skin) ? 1.4 : 1)
        }
        .scaleEffect(tile.isMerged ? 1.13 : tile.isNew ? 1.04 : 1)
        .opacity(tile.isMergeSource ? 0.92 : 1)
        .shadow(
            color: glow.opacity(tile.value >= 32 || tile.isMerged ? 0.44 : 0.12),
            radius: tile.value >= 32 || tile.isMerged ? 12 : 4,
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
    GameScreen(viewModel: GameViewModel())
}
