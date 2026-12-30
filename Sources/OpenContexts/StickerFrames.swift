import AppKit
import OpenContextsCore

/// Keep one small set of Retina frames for all displays. Core Animation owns
/// playback, so tearing down a panel doesn't tear down a SpriteKit display link.
@MainActor
final class StickerFrames {
    static let shared = StickerFrames()
    private static let steps = 24
    private let frames: [CGImage]

    private init?() {
        let size = Int(FloatingSidebarLayout.stickerSize * 2)
        guard let url = L10n.resources?.url(forResource: "KittyHandle", withExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let alpha = CGImageAlphaInfo.premultipliedLast.rawValue
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: size, height: size,
                bitsPerComponent: 8, bytesPerRow: size * 4, space: space, bitmapInfo: alpha) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            return true
        }
        guard drawn else { return nil }

        var result: [CGImage] = []
        for step in -Self.steps...Self.steps {
            let data = Self.deform(pixels, size: size, amount: Float(step) / Float(Self.steps))
            guard let provider = CGDataProvider(data: data as CFData),
                  let frame = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32,
                    bytesPerRow: size * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: alpha),
                    provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
            result.append(frame)
        }
        frames = result
    }

    func image(at amount: Float) -> CGImage {
        frames[Self.steps + Int((max(-1, min(1, amount)) * Float(Self.steps)).rounded())]
    }

    lazy var animation: CAKeyframeAnimation = {
        let animation = CAKeyframeAnimation(keyPath: "contents")
        animation.duration = KittyEarMotion.cycleDuration
        let count = Int(animation.duration * 30)
        animation.values = (0..<count).map { image(at: KittyEarMotion.amount(at: Double($0) / 30)) }
        animation.calculationMode = .discrete
        animation.repeatCount = .infinity
        return animation
    }()

    // Sample the original premultiplied RGBA pixels, never the preceding frame.
    // Bitmap rows start at the top, while the original motion uses bottom-left coordinates.
    private static func deform(_ pixels: [UInt8], size: Int, amount: Float) -> Data {
        guard amount != 0 else { return Data(pixels) }
        var output = pixels
        let scale = Float(size)
        for y in 0..<(size / 2) {
            for x in 0..<(size / 2) {
                let point = SIMD2((Float(x) + 0.5) / scale, 1 - (Float(y) + 0.5) / scale)
                var source = point
                // Invert the local displacement to avoid gaps in the moving edge.
                for _ in 0..<5 {
                    source += point - KittyEarMotion.destination(source, amount: amount)
                }
                if source == point { continue }
                let sx = max(0, min(scale - 1, source.x * scale - 0.5))
                let sy = max(0, min(scale - 1, (1 - source.y) * scale - 0.5))
                let x0 = Int(sx), y0 = Int(sy)
                let dx = sx - Float(x0), dy = sy - Float(y0)
                let x1 = min(x0 + 1, size - 1), y1 = min(y0 + 1, size - 1)
                for c in 0..<4 {
                    func sample(_ row: Int) -> Float {
                        let left = Float(pixels[(row * size + x0) * 4 + c])
                        let right = Float(pixels[(row * size + x1) * 4 + c])
                        return left + (right - left) * dx
                    }
                    let top = sample(y0)
                    output[(y * size + x) * 4 + c] = UInt8((top + (sample(y1) - top) * dy).rounded())
                }
            }
        }
        return Data(output)
    }
}
