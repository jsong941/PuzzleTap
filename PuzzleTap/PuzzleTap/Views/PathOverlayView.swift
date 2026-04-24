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

    // Stable seed derived from path so the jagged shape doesn't flicker between renders
    private var lightningSeed: UInt64 {
        var seed: UInt64 = 7919
        for p in path.points {
            seed = seed &* 31 &+ UInt64(p.row * 100 + p.col)
        }
        return seed
    }

    private func center(for position: Position) -> CGPoint {
        let rawX = CGFloat(position.col) * (tileSize + tileSpacing) + tileSize / 2
        let rawY = CGFloat(position.row) * (tileSize + tileSpacing) + tileSize / 2
        let x = max(0, min(gridWidth, rawX))
        let y = max(0, min(gridHeight, rawY))
        return CGPoint(x: x, y: y)
    }

    // Jag a straight segment between two points into `segments` sub-segments
    // with random perpendicular offsets. The offsets scale with segment length.
    private func jaggedPoints(from a: CGPoint, to b: CGPoint,
                              segments: Int, rng: inout SeededRNG) -> [CGPoint] {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let length = sqrt(dx * dx + dy * dy)
        guard length > 0 else { return [a, b] }

        // Perpendicular unit vector
        let perpX = -dy / length
        let perpY =  dx / length
        let maxOffset = length * 0.15

        var pts = [a]
        for i in 1..<segments {
            let t = CGFloat(i) / CGFloat(segments)
            let baseX = a.x + t * dx
            let baseY = a.y + t * dy
            // Map next() to [-1, 1]
            let rand = (CGFloat(rng.next() % 10000) / 10000.0) * 2.0 - 1.0
            let offset = rand * maxOffset
            pts.append(CGPoint(x: baseX + perpX * offset, y: baseY + perpY * offset))
        }
        pts.append(b)
        return pts
    }

    var body: some View {
        Canvas { context, _ in
            guard path.points.count >= 2 else { return }

            var rng = SeededRNG(seed: lightningSeed)
            let boltColor = Color(red: 0, green: 0.96, blue: 1.0)  // #00F5FF

            // Build the full jagged path across all segments
            let centers = path.points.map { center(for: $0) }
            var allPoints: [CGPoint] = []
            for i in 0..<(centers.count - 1) {
                let segmentLen = hypot(centers[i + 1].x - centers[i].x,
                                      centers[i + 1].y - centers[i].y)
                // More jags for longer segments
                let segments = max(3, Int(segmentLen / (tileSize * 0.5)))
                let pts = jaggedPoints(from: centers[i], to: centers[i + 1],
                                       segments: segments, rng: &rng)
                if allPoints.isEmpty {
                    allPoints = pts
                } else {
                    allPoints.append(contentsOf: pts.dropFirst())
                }
            }

            var linePath = Path()
            linePath.move(to: allPoints[0])
            for pt in allPoints.dropFirst() {
                linePath.addLine(to: pt)
            }

            // Layer 1 — wide diffuse outer glow
            context.stroke(linePath,
                           with: .color(boltColor.opacity(0.12)),
                           style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))

            // Layer 2 — mid glow
            context.stroke(linePath,
                           with: .color(boltColor.opacity(0.35)),
                           style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))

            // Layer 3 — tight inner glow
            context.stroke(linePath,
                           with: .color(boltColor.opacity(0.75)),
                           style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))

            // Layer 4 — white-hot core
            context.stroke(linePath,
                           with: .color(Color.white.opacity(0.95)),
                           style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
        .frame(width: gridWidth, height: gridHeight)
        .allowsHitTesting(false)
    }
}
