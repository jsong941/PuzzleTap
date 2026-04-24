import Foundation

struct SeededRNG: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        // Ensure non-zero state
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
        // Warm up
        _ = next()
        _ = next()
    }

    mutating func next() -> UInt64 {
        // xorshift64
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
