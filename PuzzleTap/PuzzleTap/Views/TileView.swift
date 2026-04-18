import SwiftUI

struct TileView: View {
    let tile: Tile
    let isSelected: Bool
    let isDissolving: Bool
    let tileSize: CGFloat

    private var borderColor: Color {
        isSelected ? tile.type.color : tile.type.color.opacity(0.4)
    }

    private var borderWidth: CGFloat {
        isSelected ? 2.5 : 1.5
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(red: 0.051, green: 0.067, blue: 0.09)) // #0D1117
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(borderColor, lineWidth: borderWidth)
                )
                .shadow(
                    color: isSelected ? tile.type.color.opacity(0.85) : tile.type.color.opacity(0.15),
                    radius: isSelected ? 10 : 4,
                    x: 0, y: 0
                )

            Image(systemName: tile.type.symbol)
                .resizable()
                .scaledToFit()
                .frame(width: tileSize * 0.52, height: tileSize * 0.52)
                .foregroundColor(tile.type.color)
                .shadow(
                    color: tile.type.color.opacity(isSelected ? 1.0 : 0.5),
                    radius: isSelected ? 8 : 3,
                    x: 0, y: 0
                )
        }
        .frame(width: tileSize, height: tileSize)
        // Dissolve: shrink + fade out
        .scaleEffect(isDissolving ? 0.6 : (isSelected ? 1.05 : 1.0))
        .opacity(isDissolving ? 0 : 1)
        .animation(.easeOut(duration: 0.22), value: isDissolving)
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}
