import SwiftUI

struct TutorialView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hasSeenTutorial") private var hasSeenTutorial = false
    @State private var page = 0
    @State private var pulseScale: CGFloat = 1.0

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)
            if page == 0 {
                matchPage
            } else {
                pathPage
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                    if value.translation.width < 0, page < 1 { page = 1 }
                    if value.translation.width > 0, page > 0 { page = 0 }
                }
        )
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                pulseScale = 1.07
            }
        }
    }

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack {
            HStack(spacing: 8) {
                ForEach(0..<2, id: \.self) { i in
                    Capsule()
                        .fill(i == page ? Color(hex: "00F5FF") : Color.white.opacity(0.2))
                        .frame(width: i == page ? 20 : 7, height: 7)
                        .animation(.spring(duration: 0.3), value: page)
                }
            }

            Spacer()

            Button {
                if page < 1 {
                    withAnimation(.easeInOut(duration: 0.25)) { page = 1 }
                } else {
                    hasSeenTutorial = true
                    dismiss()
                }
            } label: {
                Text(page < 1 ? "NEXT" : "LET'S PLAY")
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

    // MARK: - Page 1: Match tiles

    private var matchPage: some View {
        VStack(spacing: 28) {
            VStack(spacing: 10) {
                Text("MATCH THE TILES")
                    .font(.system(size: 24, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "00F5FF"))
                    .shadow(color: Color(hex: "00F5FF").opacity(0.7), radius: 12)

                Text("Tap two tiles with the same symbol\nto remove them from the board")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            matchIllustration

            VStack(alignment: .leading, spacing: 12) {
                tutorialRow(icon: "hand.tap.fill",       color: "00F5FF", text: "Tap a tile to select it")
                tutorialRow(icon: "sparkles",             color: "00F5FF", text: "Tap a matching tile to clear the pair")
                tutorialRow(icon: "flag.checkered.fill",  color: "FFD700", text: "Clear the whole board to win")
            }
        }
        .padding(.horizontal, 36)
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

    private var pathPage: some View {
        VStack(spacing: 24) {
            VStack(spacing: 10) {
                Text("PATHS MUST BE CLEAR")
                    .font(.system(size: 24, weight: .black, design: .monospaced))
                    .foregroundColor(Color(hex: "BF5FFF"))
                    .shadow(color: Color(hex: "BF5FFF").opacity(0.7), radius: 12)

                Text("Tiles connect through empty space\nwith at most 2 turns")
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundColor(Color.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }

            pathDiagrams

            VStack(alignment: .leading, spacing: 12) {
                tutorialRow(icon: "arrow.right",            color: "BF5FFF", text: "Straight line — no turns")
                tutorialRow(icon: "arrow.turn.down.right",  color: "BF5FFF", text: "L-shape — 1 turn")
                tutorialRow(icon: "arrow.uturn.right",      color: "BF5FFF", text: "Z-shape — 2 turns (maximum)")
                tutorialRow(icon: "square.dashed",          color: "FFD700", text: "Paths can wrap around the edge")
            }
        }
        .padding(.horizontal, 36)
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
                .foregroundColor(Color.white.opacity(0.35))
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
                .foregroundColor(Color.white.opacity(0.65))
        }
    }
}
