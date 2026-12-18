// GlassImageCache.swift — what kind of outline a glass has, and its shadow drawn once as a stretchable image.

import SwiftUI
import UIKit

// MARK: - Shape kind

/// The outlines the renderer can draw cheaply: UIKit rounds the blur itself (no mask) and the shadow is a
/// cached stretchable image. Anything else is drawn the general way.
enum GlassShapeKind: Equatable {
    case capsule
    case circle
    case roundedRect(radius: CGFloat)
    /// The inset sheet's outline: one radius for the top corners, another for the bottom ones.
    case sheet(top: CGFloat, bottom: CGFloat)
    case other

    /// Reads the kind from the shape's type; for a type-erased shape, compares its outline at `size`
    /// with a capsule's and a circle's (`.other` if neither, or with no size yet).
    static func of<S: Shape>(_ shape: S, size: CGSize) -> GlassShapeKind {
        switch shape {
        case is Capsule:
            return .capsule
        case is Circle:
            return .circle
        case let rect as RoundedRectangle:
            return .roundedRect(radius: rect.cornerSize.width)
        case let sheet as LiquidGlassSheetShape:
            return .sheet(top: sheet.topRadius, bottom: sheet.bottomRadius)
        default:
            guard size.width > 0, size.height > 0 else { return .other }
            let bounds = CGRect(origin: .zero, size: size)
            let path = shape.path(in: bounds)
            if path == Capsule().path(in: bounds) { return .capsule }
            if path == Circle().path(in: bounds) { return .circle }
            return .other
        }
    }

    var isKnown: Bool { self != .other }

    /// The corner radius at `size`: half the short side for capsules and circles, the radius (never
    /// more than half the short side) for rounded rectangles.
    func cornerRadius(for size: CGSize) -> CGFloat {
        let half = max(0, min(size.width, size.height) / 2)
        switch self {
        case .capsule, .circle: return half
        case .roundedRect(let radius): return min(max(0, radius), half)
        case .sheet(let top, _): return min(max(0, top), half)
        case .other: return 0
        }
    }

    /// Whether the corners follow the continuous (squircle) curve: SwiftUI's rounded rectangles in the
    /// kit and app use `.continuous`; capsules and circles are circular.
    var usesContinuousCorners: Bool {
        if case .roundedRect = self { return true }
        return false
    }
}

// MARK: - Shadow image

/// The glass's soft shadow, outside its outline only (so it never shows through the see-through
/// glass), drawn once per corner radius and stretched to any size. A capsule's or rounded rectangle's
/// shadow is the same all along its straight sides, so stretching is exact, and resizing glass (the
/// tab bar minimizing, a sheet's detents, a press) never re-blurs anything.
@MainActor
enum GlassShadowImage {
    struct Key: Hashable {
        /// Whole points: a radius animating from 31 to 27 pt draws five small images, once.
        let cornerRadius: Int
        let opacity: Double
        let blur: CGFloat
        let offsetY: CGFloat
        let scale: CGFloat
    }

    struct Rendered {
        let image: UIImage
        /// The cap inset on every side, in points: the image's corners stay, its 1 pt middle stretches.
        let capInset: CGFloat
        /// How far the image reaches outside the glass on every side, in points.
        let outset: CGFloat
    }

    private static var cache: [Key: Rendered] = [:]
    /// Plenty for every radius on screen at once; cleared whole when exceeded (each image is a few KB).
    private static let limit = 64

    static func rendered(cornerRadius: CGFloat, opacity: Double, blur: CGFloat, offsetY: CGFloat = 4,
                         scale: CGFloat) -> Rendered {
        let key = Key(cornerRadius: Int(cornerRadius.rounded(.down)), opacity: opacity, blur: blur,
                      offsetY: offsetY, scale: scale)
        if let hit = cache[key] { return hit }
        if cache.count >= limit { cache.removeAll() }
        let made = render(key)
        cache[key] = made
        return made
    }

    /// Kept for tests: how many images are cached.
    static var cachedCount: Int { cache.count }

    private static func render(_ key: Key) -> Rendered {
        let radius = CGFloat(key.cornerRadius)
        // Same reach as the bitmap shadow it replaces (`GlassShadow` pads by twice the radius), plus the offset.
        let outset = key.blur * 2 + abs(key.offsetY)
        let side = radius * 2 + 1
        let canvas = CGSize(width: side + outset * 2, height: side + outset * 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = key.scale
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: canvas, format: format).image { context in
            let cg = context.cgContext
            let rect = CGRect(x: outset, y: outset, width: side, height: side)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: radius).cgPath
            // SwiftUI's shadow radius is about half of Core Graphics' blur amount.
            cg.setShadow(offset: CGSize(width: 0, height: key.offsetY), blur: key.blur * 2,
                         color: UIColor.black.withAlphaComponent(key.opacity).cgColor)
            cg.addPath(path)
            cg.setFillColor(UIColor.black.cgColor)
            cg.fillPath()
            // Cut the glass's own area out: only the shadow outside it stays.
            cg.setShadow(offset: .zero, blur: 0, color: nil)
            cg.setBlendMode(.clear)
            cg.addPath(path)
            cg.fillPath()
        }
        return Rendered(image: image, capInset: outset + radius, outset: outset)
    }
}

/// The cached shadow behind glass of a known kind, the size of the glass plus its outset.
struct GlassShadowImageView: View {
    let kind: GlassShapeKind
    let size: CGSize
    let opacity: Double
    let radius: CGFloat
    var offsetY: CGFloat = 4

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        if size.width > 0, size.height > 0, opacity > 0 {
            let shadow = GlassShadowImage.rendered(
                cornerRadius: kind.cornerRadius(for: size), opacity: opacity, blur: radius,
                offsetY: offsetY, scale: displayScale
            )
            let inset = shadow.capInset
            Image(uiImage: shadow.image)
                .resizable(capInsets: EdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset))
                .padding(-shadow.outset)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
