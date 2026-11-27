import CoreGraphics

/// A left-anchored rail: expansion never moves its left edge or leaves the display.
public enum FloatingSidebarLayout {
    public static let railWidth: CGFloat = 12
    private static let minimumHeight: CGFloat = 32
    public static let stickerSize: CGFloat = 48
    public static let stickerLeftOverhang: CGFloat = 24
    public static let stickerTopOverhang: CGFloat = 32

    public static func bodyArea(in area: CGRect) -> CGRect {
        CGRect(x: area.minX + stickerLeftOverhang, y: area.minY,
               width: max(0, area.width - stickerLeftOverhang),
               height: max(0, area.height - stickerTopOverhang))
    }

    public static func stickerFrame(for body: CGRect) -> CGRect {
        CGRect(x: body.minX - stickerLeftOverhang,
               y: body.maxY + stickerTopOverhang - stickerSize,
               width: stickerSize, height: stickerSize)
    }

    public static func frames(in area: CGRect, width: CGFloat, height: CGFloat,
                              topLeft: CGPoint) -> (edge: CGRect, expanded: CGRect) {
        let width = min(max(width, railWidth), area.width)
        let height = min(max(height, minimumHeight), area.height)
        let x = min(max(topLeft.x, area.minX), area.maxX - width)
        let top = min(max(topLeft.y, area.minY + height), area.maxY)
        let expanded = CGRect(x: x, y: top - height, width: width, height: height)
        return (CGRect(x: x, y: expanded.minY, width: min(railWidth, width), height: height), expanded)
    }
}
