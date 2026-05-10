import SwiftUI

struct GameScreen: View {
    @ObservedObject var viewModel: GameViewModel

    var body: some View {
        ZStack {
            GameTheme.background
                .ignoresSafeArea()

            VStack(spacing: 22) {
                header
                StatusBannerView(status: viewModel.status)
                GameBoardView(tiles: viewModel.board.tiles)
                    .highPriorityGesture(swipeGesture)
                controlRow
            }
            .padding(.horizontal, 20)
            .padding(.top, 42)
            .padding(.bottom, 28)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                Text("2048")
                    .font(.system(size: 54, weight: .black, design: .rounded))
                    .foregroundStyle(GameTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Spacer(minLength: 0)

                HStack(spacing: 8) {
                    ScoreCard(title: "SCORE", value: viewModel.score)
                    ScoreCard(title: "BEST", value: viewModel.bestScore)
                }
                .frame(maxWidth: 220)
            }

            Text("Match tiles")
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(GameTheme.mutedInk)
        }
    }

    private var controlRow: some View {
        HStack(spacing: 12) {
            Button {
                viewModel.undoLastMove()
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .frame(width: 112, height: 52)
            }
            .buttonStyle(FilledGameButtonStyle(color: GameTheme.secondaryAction))
            .disabled(!viewModel.canUndo)

            Button {
                viewModel.newGame()
            } label: {
                Label("New Game", systemImage: "arrow.clockwise")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
            }
            .buttonStyle(FilledGameButtonStyle(color: GameTheme.primaryAction))
        }
    }
}

struct ScoreCard: View {
    let title: String
    let value: Int

    var body: some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
            Text(value.formatted())
                .font(.system(size: 20, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.78)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .background(GameTheme.scoreCard)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct StatusBannerView: View {
    let status: GameStatus

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(statusColor)
                .overlay {
                    Image(systemName: status.systemImageName)
                        .font(.system(size: 17, weight: .black))
                        .foregroundStyle(.white)
                }
                .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 1) {
                Text(status.title)
                    .font(.system(size: 20, weight: .black, design: .rounded))
                    .foregroundStyle(GameTheme.ink)
                Text(status.message)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(GameTheme.mutedInk)
            }

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(GameTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.black.opacity(0.08), lineWidth: 1)
        }
    }

    private var statusColor: Color {
        switch status {
        case .playing:
            GameTheme.primaryAction
        case .won:
            GameTheme.achievement
        case .gameOver:
            Color(red: 0.84, green: 0.24, blue: 0.30)
        }
    }
}

struct GameBoardView: View {
    let tiles: [GameTile]

    private let gap: CGFloat = 8
    private let boardPadding: CGFloat = 10

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let tileSide = (side - boardPadding * 2 - gap * CGFloat(GameBoard.size - 1)) / CGFloat(GameBoard.size)

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(GameTheme.board)

                ForEach(0..<GameBoard.cellCount, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(GameTheme.emptyTile)
                        .frame(width: tileSide, height: tileSide)
                        .position(position(forRow: index / GameBoard.size, column: index % GameBoard.size, tileSide: tileSide))
                }

                ForEach(tiles) { tile in
                    GameTileView(tile: tile)
                        .frame(width: tileSide, height: tileSide)
                        .position(position(forRow: tile.row, column: tile.column, tileSide: tileSide))
                        .zIndex(tile.isMergeSource ? 3 : tile.isMerged ? 2 : 1)
                        .transition(.scale(scale: 0.28).combined(with: .opacity))
                }
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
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

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(GameTheme.tileBackground(for: tile.value))

            Text("\(tile.value)")
                .font(.system(size: fontSize(for: tile.value), weight: .black, design: .rounded))
                .foregroundStyle(GameTheme.tileForeground(for: tile.value))
                .minimumScaleFactor(0.58)
                .lineLimit(1)
                .padding(.horizontal, 4)
        }
        .scaleEffect(tile.isMerged ? 1.14 : tile.isNew ? 1.04 : 1)
        .opacity(tile.isMergeSource ? 0.92 : 1)
        .shadow(
            color: tile.isMerged ? GameTheme.achievement.opacity(0.30) : .clear,
            radius: tile.isMerged ? 8 : 0,
            x: 0,
            y: 0
        )
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }

    private func fontSize(for value: Int) -> CGFloat {
        switch value {
        case 0...64:
            30
        case 128...512:
            27
        default:
            23
        }
    }
}

struct FilledGameButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .background(color.opacity(backgroundOpacity(isPressed: configuration.isPressed)))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }

    private func backgroundOpacity(isPressed: Bool) -> Double {
        if !isEnabled {
            return 0.38
        }

        return isPressed ? 0.78 : 1
    }
}

#Preview {
    GameScreen(viewModel: GameViewModel())
}
