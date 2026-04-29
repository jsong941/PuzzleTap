import SwiftUI

struct PathOverlayView: View {
    let path: GamePath
    let tileSize: CGFloat
    let tileSpacing: CGFloat
    let rows: Int
    let cols: Int

    private var cellSize: CGFloat { tileSize + tileSpacing }

    private var gridWidth: CGFloat {
        CGFloat(cols) * cellSize - tileSpacing
    }

    private var gridHeight: CGFloat {
        CGFloat(rows) * cellSize - tileSpacing
    }

    // Canvas is expanded by one full cell on every side so paths that route
    // through row/col = -1 (outside the grid) are not clipped.
    private var canvasWidth:  CGFloat { gridWidth  + 2 * cellSize }
    private var canvasHeight: CGFloat { gridHeight + 2 * cellSize }

    // Stable seed derived from path so the jagged shape doesn't flicker between renders
    private var lightningSeed: UInt64 {
        var seed: UInt64 = 7919
        for p in path.points {
            seed = seed &* 31 &+ UInt64(bitPattern: Int64(p.row) * 100 + Int64(p.col))
        }
        return seed
    }

    // Coordinates are shifted by one cellSize so that out-of-bounds points
    // (col = -1, row = -1) land at positive canvas coordinates.
    private func center(for position: Position) -> CGPoint {
        CGPoint(
            x: CGFloat(position.col) * cellSize + tileSize / 2 + cellSize,
            y: CGFloat(position.row) * cellSize + tileSize / 2 + cellSize
        )
    }

    private func jaggedPoints(from a: CGPoint, to b: CGPoint,
                              segments: Int, rng: inout SeededRNG) -> [CGPoint] {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let length = sqrt(dx * dx + dy * dy)
        guard length > 0 else { return [a, b] }

        let perpX = -dy / length
        let perpY =  dx / length
        let maxOffset = min(length * 0.15, cellSize * 0.25)

        var pts = [a]
        for i in 1..<segments {
            let t = CGFloat(i) / CGFloat(segments)
            let baseX = a.x + t * dx
            let baseY = a.y + t * dy
            let rand = (CGFloat(rng.next() % 10000) / 10000.0) * 2.0 - 1.0
            pts.append(CGPoint(x: baseX + perpX * rand * maxOffset,
                               y: baseY + perpY * rand * maxOffset))
        }
        pts.append(b)
        return pts
    }

    var body: some View {
        Canvas { context, _ in
            guard path.points.count >= 2 else { return }

            var rng = SeededRNG(seed: lightningSeed)
            let boltColor = Color(red: 0, green: 0.96, blue: 1.0)

            let centers = path.points.map { center(for: $0) }
            var allPoints: [CGPoint] = []
            for i in 0..<(centers.count - 1) {
                let segmentLen = hypot(centers[i+1].x - centers[i].x,
                                      centers[i+1].y - centers[i].y)
                let segments = max(3, Int(segmentLen / (tileSize * 0.5)))
                let pts = jaggedPoints(from: centers[i], to: centers[i+1],
                                      segments: segments, rng: &rng)
                if allPoints.isEmpty { allPoints = pts }
                else { allPoints.append(contentsOf: pts.dropFirst()) }
            }

            var linePath = Path()
            linePath.move(to: allPoints[0])
            for pt in allPoints.dropFirst() { linePath.addLine(to: pt) }

            context.stroke(linePath, with: .color(boltColor.opacity(0.12)),
                           style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
            context.stroke(linePath, with: .color(boltColor.opacity(0.35)),
                           style: StrokeStyle(lineWidth: 8,  lineCap: .round, lineJoin: .round))
            context.stroke(linePath, with: .color(boltColor.opacity(0.75)),
                           style: StrokeStyle(lineWidth: 3,  lineCap: .round, lineJoin: .round))
            context.stroke(linePath, with: .color(Color.white.opacity(0.95)),
                           style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        // Offset the expanded canvas so tile (0,0) still aligns with the grid origin
        .frame(width: canvasWidth, height: canvasHeight)
        .offset(x: -cellSize, y: -cellSize)
        .allowsHitTesting(false)
    }
}
