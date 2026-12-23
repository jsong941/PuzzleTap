import SwiftUI

enum TileType: CaseIterable {
    case circuit
    case prism
    case core
    case pulse
    case matrix
    case void

    var symbol: String {
        switch self {
        case .circuit: return "cpu"
        case .prism:   return "hexagon.fill"
        case .core:    return "atom"
        case .pulse:   return "waveform"
        case .matrix:  return "square.grid.3x3.fill"
        case .void:    return "circle.hexagongrid.fill"
        }
    }

    var name: String {
        switch self {
        case .circuit: return "Circuit"
        case .prism:   return "Prism"
        case .core:    return "Core"
        case .pulse:   return "Pulse"
        case .matrix:  return "Matrix"
        case .void:    return "Void"
        }
    }

    var color: Color {
        switch self {
        case .circuit: return Color(hex: "00F5FF") // neon cyan
        case .prism:   return Color(hex: "BF5FFF") // neon purple
        case .core:    return Color(hex: "FF6B35") // neon orange
        case .pulse:   return Color(hex: "39FF14") // neon green
        case .matrix:  return Color(hex: "FF073A") // neon red
        case .void:    return Color(hex: "FFD700") // neon gold
        }
    }
}

struct Tile: Identifiable {
    let id: UUID
    let type: TileType
    var decoyType: TileType?

    init(id: UUID = UUID(), type: TileType, decoyType: TileType? = nil) {
        self.id = id
        self.type = type
        self.decoyType = decoyType
    }
}
