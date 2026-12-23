import SwiftUI

struct TutorialView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("hasSeenTutorial") private var hasSeenTutorial = false
    @State private var page = 0
    @State private var pulseScale: CGFloat = 1.0

    private let pageCount = 3

    var body: some View {
        GeometryReader { geo in
            let isTall = geo.size.height > geo.size.width
            Group {
                switch page {
                case 0: matchPage(isTall: isTall)
                case 1: pathPage(isTall: isTall)
                default: dailyPage(isTall: isTall)
                }
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(hex: "0A0E1A").ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
                .frame(height: 72)
                .background(Color(hex: "0A0E1A"))
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 40)
                .onEnded { value in
                    if value.translation.width < 0, page < pageCount - 1 { page += 1 }
                    if value.translation.width > 0, page > 0 { page -= 1 }
                }
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulseScale = 1.07
            }
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack {
            HStack(spacing: 8) {
                ForEach(0..<pageCount, id: \.self) { i in
                    Capsule()
                        .fill(i == page ? Color(hex: "00F5FF") : Color.white.opacity(0.2))
                        .frame(width: i == page ? 20 : 7, height: 7)
                        .animation(.spring(duration: 0.3), value: page)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Page \(page + 1) of \(pageCount)")

            Spacer()

            Button {
                if page < pageCount - 1 {
                    withAnimation(.easeInOut(duration: 0.25)) { page += 1 }
                } else {
                    hasSeenTutorial = true
                    dismiss()
                }
            } label: {
                Text(page < pageCount - 1 ? "NEXT" : "LET'S PLAY")
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundColor(Color(hex: "0A0E1A"))
                    .padding(.horizontal, 28)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(Color(hex: "00F5FF"))
                            .shadow(color: Color(hex: "00F5FF").opacity(0.5), radius: 8)
                    )
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 12)
    }

    // MARK: - Page scaffold

    private func pageLayout(
        isTall: Bool, title: String, subtitle: String, accent: String,
        @ViewBuilder illustration: () -> some View,
        @ViewBuilder rows: () -> some View
    ) -> some View {
        let layout = isTall
            ? AnyLayout(VStackLayout(spacing: 36))
            : AnyLayout(HStackLayout(spacing: 36))
        return layout {
            illustration()
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(title)
                        .font(.system(size: 24, weight: .black, design: .monospaced))
                        .foregroundColor(Color(hex: accent))
                        .shadow(color: Color(hex: accent).opacity(0.7), radius: 12)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .accessibilityAddTraits(.isHeader)
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.65))
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(alignment: .leading, spacing: 12) { rows() }
            }
            .frame(maxWidth: 380, alignment: .leading)
        }
    }

    // MARK: - Page 1: Match tiles

    private func matchPage(isTall: Bool) -> some View {
        pageLayout(isTall: isTall, title: "MATCH THE TILES",
                   subtitle: "Tap two tiles with the same symbol to remove them from the board",
                   accent: "00F5FF") {
            matchIllustration
                .accessibilityHidden(true)
        } rows: {
            tutorialRow(icon: "hand.tap.fill",  color: "00F5FF", text: "Tap a tile to select it")
            tutorialRow(icon: "sparkles",       color: "00F5FF", text: "Tap a matching tile to clear the pair")
            tutorialRow(icon: "flag.checkered", color: "FFD700", text: "Clear the whole board to win")
        }
    }

    // 3 rows × 5 cols mini board
    // circuit tiles at (0,2) and (2,2) are the selected/matching pair
    private var matchIllustration: some View {
        let ts: CGFloat = 42
        let sp: CGFloat = 4
        let cs = ts + sp
        let cols = 5, rows = 3
        let gw = CGFloat(cols) * cs - sp
        let gh = CGFloat(rows) * cs - sp

        let tiles: [(row: Int, col: Int, type: TileType, selected: Bool)] = [
            (0, 0, .prism,   false),
            (0, 2, .circuit, true),
            (0, 4, .core,    false),
            (1, 1, .matrix,  false),
            (1, 3, .pulse,   false),
            (2, 0, .void,    false),
            (2, 2, .circuit, true),
            (2, 4, .prism,   false),
        ]

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(hex: "0D1117"))
                .overlay(RoundedRectangle(cornerRadius: 12)
                    .stroke(Color(hex: "00F5FF").opacity(0.1), lineWidth: 1))
                .frame(width: gw + 20, height: gh + 20)
                .offset(x: -10, y: -10)

            // Connection line between the two circuit tiles
            Canvas { context, _ in
                let x = CGFloat(2) * cs + ts / 2
                let y0 = ts / 2
                let y1 = CGFloat(2) * cs + ts / 2
                var p = Path()
                p.move(to: CGPoint(x: x, y: y0))
                p.addLine(to: CGPoint(x: x, y: y1))
                context.stroke(p, with: .color(Color(hex: "00F5FF").opacity(0.12)),
                               style: StrokeStyle(lineWidth: 22, lineCap: .round))
                context.stroke(p, with: .color(Color(hex: "00F5FF").opacity(0.55)),
                               style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 4]))
            }
            .frame(width: gw, height: gh)

            ForEach(Array(tiles.enumerated()), id: \.offset) { _, t in
                miniTile(type: t.type, selected: t.selected)
                    .offset(x: CGFloat(t.col) * cs, y: CGFloat(t.row) * cs)
            }
        }
        .frame(width: gw, height: gh)
    }

    private func miniTile(type: TileType, selected: Bool) -> some View {
        let ts: CGFloat = 42
        return ZStack {
            RoundedRectangle(cornerRadius: 7)
                .fill(Color(red: 0.051, green: 0.067, blue: 0.09))
                .overlay(RoundedRectangle(cornerRadius: 7)
                    .stroke(type.color.opacity(selected ? 1.0 : 0.35),
                            lineWidth: selected ? 2.5 : 1.5))
                .shadow(color: type.color.opacity(selected ? 0.7 : 0.1),
                        radius: selected ? 10 : 3)
            Image(systemName: type.symbol)
                .resizable()
                .scaledToFit()
                .frame(width: ts * 0.5, height: ts * 0.5)
                .foregroundColor(type.color)
                .shadow(color: type.color.opacity(selected ? 0.9 : 0.4),
                        radius: selected ? 6 : 2)
        }
        .frame(width: ts, height: ts)
        .scaleEffect(selected ? pulseScale : 1.0)
    }

    // MARK: - Page 2: Path rules

    private func pathPage(isTall: Bool) -> some View {
        pageLayout(isTall: isTall, title: "PATHS MUST BE CLEAR",
                   subtitle: "Tiles connect through empty space with at most 2 turns",
                   accent: "BF5FFF") {
            pathDiagrams
                .accessibilityHidden(true)
        } rows: {
            tutorialRow(icon: "arrow.right",           color: "BF5FFF", text: "Straight line — no turns")
            tutorialRow(icon: "arrow.turn.down.right", color: "BF5FFF", text: "L-shape — 1 turn")
            tutorialRow(icon: "arrow.uturn.right",     color: "BF5FFF", text: "Z-shape — 2 turns (maximum)")
            tutorialRow(icon: "square.dashed",         color: "FFD700", text: "Paths can wrap around the edge")
        }
    }

    // MARK: - Page 3: Daily rules

    private func dailyPage(isTall: Bool) -> some View {
        pageLayout(isTall: isTall, title: "DAILY CHALLENGE",
                   subtitle: "A new board every day, with 3 attempts per difficulty",
                   accent: "FFD700") {
            VStack(spacing: 14) {
                HStack(spacing: 16) {
                    TileView(tile: Tile(type: .circuit), isSelected: false, isDissolving: false, tileSize: 64)
                    Image(systemName: "equal")
                        .font(.system(size: 20, weight: .black))
                        .foregroundColor(Color(hex: "FFD700"))
                    TileView(tile: Tile(type: .circuit, decoyType: .matrix), isSelected: false, isDissolving: false, tileSize: 64)
                }
                Text("HARD: SAME BORDER = MATCH")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.65))
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(hex: "0D1117"))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(Color(hex: "FFD700").opacity(0.2), lineWidth: 1))
            )
            .accessibilityHidden(true)
        } rows: {
            tutorialRow(icon: "timer",                         color: "FFD700", text: "Beat the clock: \(Int(GameMode.dailyRegular.dailyTimeLimit))s Regular, \(Int(GameMode.dailyChallenge.dailyTimeLimit))s Hard")
            tutorialRow(icon: "exclamationmark.triangle.fill", color: "FF073A", text: "A wrong pair freezes you for 2s. Two end the game")
            tutorialRow(icon: "theatermasks.fill",             color: "BF5FFF", text: "Hard has decoys: the icon lies, the border color doesn't")
        }
    }

    private var pathDiagrams: some View {
        HStack(spacing: 8) {
            // 0 turns: straight horizontal
            pathDiagram(
                label: "0 TURNS",
                pathPoints: [
                    CGPoint(x: 14, y: 40),
                    CGPoint(x: 76, y: 40),
                ],
                endpoints: [CGPoint(x: 14, y: 40), CGPoint(x: 76, y: 40)]
            )
            // 1 turn: L-shape
            pathDiagram(
                label: "1 TURN",
                pathPoints: [
                    CGPoint(x: 14, y: 17),
                    CGPoint(x: 76, y: 17),
                    CGPoint(x: 76, y: 63),
                ],
                endpoints: [CGPoint(x: 14, y: 17), CGPoint(x: 76, y: 63)]
            )
            // 2 turns: Z-shape
            pathDiagram(
                label: "2 TURNS",
                pathPoints: [
                    CGPoint(x: 14, y: 17),
                    CGPoint(x: 14, y: 40),
                    CGPoint(x: 76, y: 40),
                    CGPoint(x: 76, y: 63),
                ],
                endpoints: [CGPoint(x: 14, y: 17), CGPoint(x: 76, y: 63)]
            )
        }
    }

    private func pathDiagram(label: String, pathPoints: [CGPoint], endpoints: [CGPoint]) -> some View {
        let accent = Color(hex: "BF5FFF")
        let tileSize: CGFloat = 20

        return VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(hex: "0D1117"))
                    .overlay(RoundedRectangle(cornerRadius: 10)
                        .stroke(accent.opacity(0.2), lineWidth: 1))

                Canvas { context, _ in
                    var p = Path()
                    p.move(to: pathPoints[0])
                    for pt in pathPoints.dropFirst() { p.addLine(to: pt) }

                    context.stroke(p, with: .color(accent.opacity(0.15)),
                                   style: StrokeStyle(lineWidth: 16, lineCap: .round, lineJoin: .round))
                    context.stroke(p, with: .color(accent.opacity(0.75)),
                                   style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))

                    for pt in endpoints {
                        let rect = CGRect(x: pt.x - tileSize / 2, y: pt.y - tileSize / 2,
                                         width: tileSize, height: tileSize)
                        let rr = Path(roundedRect: rect, cornerRadius: 4)
                        context.fill(rr, with: .color(Color(red: 0.051, green: 0.067, blue: 0.09)))
                        context.stroke(rr, with: .color(accent),
                                       style: StrokeStyle(lineWidth: 1.5))
                    }
                }
            }
            .frame(width: 90, height: 80)

            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.6))
        }
    }

    // MARK: - Shared helpers

    private func tutorialRow(icon: String, color: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(Color(hex: color))
                .frame(width: 22)
            Text(text)
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.75))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
