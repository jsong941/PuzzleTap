import SwiftUI

struct PathOverlayView: View {
    let path: GamePath
    let tileSize: CGFloat
    let tileSpacing: CGFloat
    let rows: Int
    let cols: Int

    private var gridWidth: CGFloat {
        CGFloat(cols) * (tileSize + tileSpacing) - tileSpacing
    }

    private var gridHeight: CGFloat {
        CGFloat(rows) * (tileSize + tileSpacing) - tileSpacing
    }

    // Map a board position to a canvas point.
    // Outside-grid positions (row -1, col -1, etc.) are clamped to the grid
    // edge so the line visually runs to the border rather than going off-screen.
    private func center(for position: Position) -> CGPoint {
        let rawX = CGFloat(position.col) * (tileSize + tileSpacing) + tileSize / 2
        let rawY = CGFloat(position.row) * (tileSize + tileSpacing) + tileSize / 2
        let x = max(0, min(gridWidth,  rawX))
        let y = max(0, min(gridHeight, rawY))
        return CGPoint(x: x, y: y)
    }

    var body: some View {
        Canvas { context, _ in
            guard path.points.count >= 2 else { return }

            let pathColor = Color(red: 0, green: 0.96, blue: 1.0).opacity(0.9) // #00F5FF

            var linePath = Path()
            linePath.move(to: center(for: path.points[0]))
            for point in path.points.dropFirst() {
                linePath.addLine(to: center(for: point))
            }

            // Outer glow
            context.stroke(
                linePath,
                with: .color(pathColor.opacity(0.35)),
                style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round)
            )

            // Main line
            context.stroke(
                linePath,
                with: .color(pathColor),
                style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
            )

            // Dots at intermediate corner points
            for point in path.points.dropFirst().dropLast() {
                let c = center(for: point)
                let rect = CGRect(x: c.x - 5, y: c.y - 5, width: 10, height: 10)
                let circle = Path(ellipseIn: rect)
                context.fill(circle, with: .color(pathColor.opacity(0.4)))
                context.stroke(circle, with: .color(pathColor), style: StrokeStyle(lineWidth: 2))
            }
        }
        .frame(width: gridWidth, height: gridHeight)
        .allowsHitTesting(false)
    }
}
