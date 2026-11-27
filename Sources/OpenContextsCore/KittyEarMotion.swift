import Foundation

/// Local mesh deformation in texture coordinates (origin at bottom-left).
/// The face, bow and paws are outside this region and remain exactly stationary.
public enum KittyEarMotion {
    public static let cycleDuration: Double = 12

    /// A continuous breeze: slow changes in strength, with a small trailing ripple.
    public static func amount(at time: Double) -> Float {
        let phase = 2 * Double.pi * time / cycleDuration
        let strength = 0.72 + 0.28 * sin(phase)
        return Float(strength * (0.9 * sin(4 * phase) + 0.1 * sin(8 * phase)))
    }

    public static func destination(_ point: SIMD2<Float>, amount: Float) -> SIMD2<Float> {
        guard point.x < 0.38, point.y > 0.58 else { return point }
        let horizontal = max(0, 1 - abs(point.x - 0.20) / 0.18)
        let vertical = min(1, (point.y - 0.58) / 0.25)
        let weight = horizontal * horizontal * vertical * vertical
        return point + SIMD2<Float>(0.075 * amount * weight, 0.018 * amount * weight)
    }
}
