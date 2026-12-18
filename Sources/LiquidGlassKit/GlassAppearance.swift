// GlassAppearance.swift — the numbers behind the custom glass, kept pure so they can be unit tested.

import SwiftUI

/// Every value the custom renderer draws with, resolved from a `LiquidGlass` and the environment.
///
/// Starting values follow what Telegram's custom glass uses below iOS 26 (a light blur with a colour
/// boost, an edge band of about 20 pt, a soft shadow of 30–40 pt at 4–5 % black, separate light and
/// dark rims), rebuilt with public API.
public struct GlassAppearance: Equatable {
    /// `false` for `.identity`: nothing is drawn.
    public var isVisible: Bool
    /// Reduce Transparency is on: a solid fill replaces the blur.
    public var usesSolidFallback: Bool
    /// Whether a live blur is drawn behind the glass (`false`: a static frosted fill, see `LiquidGlass.liveBlur`).
    public var usesLiveBlur: Bool
    /// How much of the system ultra-thin material to apply, 0…1 (a low value keeps the glass see-through).
    public var blurIntensity: CGFloat
    /// White level of the fill laid over the blur (1 = white, 0 = black).
    public var fillWhite: Double
    /// Fill strength; the fill is a little stronger at the top (a sheen) and weaker at the bottom.
    public var fillOpacity: Double
    public var tintOpacity: Double
    /// The thin specular edge.
    public var rimOpacity: Double
    public var rimWidth: CGFloat
    /// A faint dark hairline outside the rim that keeps light glass visible on white backgrounds.
    public var outlineOpacity: Double
    /// The soft bright band inside the edge that stands in for refraction.
    public var edgeGlowOpacity: Double
    public var edgeBandWidth: CGFloat
    public var shadowOpacity: Double
    public var shadowRadius: CGFloat
    /// Brightness of the light that follows the finger (interactive glass only).
    public var highlightOpacity: Double
    /// How much the whole glass brightens while pressed (interactive glass only).
    public var pressGlowOpacity: Double

    public static func resolve(
        for glass: LiquidGlass,
        colorScheme: ColorScheme,
        increasedContrast: Bool = false,
        reduceTransparency: Bool = false
    ) -> GlassAppearance {
        let isDark = colorScheme == .dark
        var appearance = base(variant: glass.variant, isDark: isDark)

        if glass.isTinted {
            // iOS 26 tinted glass is nearly solid colour. Drop most of the white fill under the tint,
            // or the colour turns pastel.
            appearance.tintOpacity = glass.variant == .clear ? 0.55 : (isDark ? 0.85 : 0.9)
            appearance.fillOpacity = min(appearance.fillOpacity, 0.06)
            appearance.outlineOpacity = 0
            appearance.edgeGlowOpacity *= 0.5
        }
        if increasedContrast {
            appearance.rimOpacity = min(1, appearance.rimOpacity + 0.2)
            appearance.rimWidth = 1.5
            appearance.fillOpacity = min(1, appearance.fillOpacity + 0.15)
            appearance.outlineOpacity = min(1, appearance.outlineOpacity + 0.1)
        }
        if !glass.castsShadow {
            appearance.shadowOpacity = 0
        }
        if glass.usesLiveBlur == false {
            appearance.applyStaticFill(isDark: isDark, isTinted: glass.isTinted)
        }
        if glass.isFlat {
            appearance.applyFlat()
        }
        if reduceTransparency {
            appearance.usesSolidFallback = true
            appearance.usesLiveBlur = false
            appearance.blurIntensity = 0
        }
        if glass.variant == .identity {
            appearance = .hidden
        }
        return appearance
    }

    /// Fill strengths for glass with no live blur: with nothing frosting the background, the fill does
    /// it, close to the bar buttons' look (`BarButtonLook`), so text on it stays readable.
    public static let staticFillOpacityLight: Double = 0.78
    public static let staticFillOpacityDark: Double = 0.82
    public static let staticFillWhiteDark: Double = 0.2

    mutating func applyStaticFill(isDark: Bool, isTinted: Bool) {
        usesLiveBlur = false
        blurIntensity = 0
        fillWhite = isDark ? Self.staticFillWhiteDark : 1
        let frost = isDark ? Self.staticFillOpacityDark : Self.staticFillOpacityLight
        // Under a tint the frost is only the base a light tint (a 12 % badge colour) sits on; a strong
        // tint (prominent buttons) covers most of it, so half is enough not to wash the colour out.
        fillOpacity = isTinted ? frost * 0.5 : frost
    }

    /// Only the tint, at full strength: the tint colour carries its own opacity (see `LiquidGlass.isFlat`).
    mutating func applyFlat() {
        usesLiveBlur = false
        blurIntensity = 0
        fillOpacity = 0
        tintOpacity = 1
        rimOpacity = 0
        outlineOpacity = 0
        edgeGlowOpacity = 0
        shadowOpacity = 0
    }

    /// Maps a touch location to a point inside the glass, clamped to its bounds; the centre for an empty size.
    public static func unitPoint(for location: CGPoint, in size: CGSize) -> UnitPoint {
        guard size.width > 0, size.height > 0 else { return .center }
        let xValue = min(max(location.x / size.width, 0), 1)
        let yValue = min(max(location.y / size.height, 0), 1)
        return UnitPoint(x: xValue, y: yValue)
    }

    /// The edge band: about 20 pt, but never more than a third of the shorter side.
    public static func edgeBand(for size: CGSize, preferred: CGFloat) -> CGFloat {
        let shortSide = min(size.width, size.height)
        guard shortSide > 0 else { return 0 }
        return min(preferred, shortSide / 3)
    }

    /// Scale while pressed, iOS 26's zoom: glass grows by ~16 pt along its long side, so a 44 pt back
    /// button becomes ~60 pt (×1.36, measured), a 60 pt search button ×1.27, a wide button ~×1.1.
    public static func pressedScale(for size: CGSize) -> CGFloat {
        let longSide = max(size.width, size.height)
        guard longSide > 0 else { return 1 }
        return 1 + min(0.36, 16 / longSide)
    }

    static let hidden = GlassAppearance(
        isVisible: false, usesSolidFallback: false, usesLiveBlur: false, blurIntensity: 0, fillWhite: 1, fillOpacity: 0,
        tintOpacity: 0, rimOpacity: 0, rimWidth: 0, outlineOpacity: 0, edgeGlowOpacity: 0,
        edgeBandWidth: 0, shadowOpacity: 0, shadowRadius: 0, highlightOpacity: 0, pressGlowOpacity: 0
    )

    private static func base(variant: LiquidGlass.Variant, isDark: Bool) -> GlassAppearance {
        let isClear = variant == .clear
        return GlassAppearance(
            isVisible: true,
            usesSolidFallback: false,
            usesLiveBlur: true,
            // Light mode: a weak blur and a strong white fill, so the glass reads white and lets the
            // colours behind show through instead of turning grey.
            blurIntensity: isClear ? 0.1 : (isDark ? 0.42 : 0.22),
            fillWhite: isDark ? 0.12 : 1,
            fillOpacity: isClear ? (isDark ? 0.06 : 0.14) : (isDark ? 0.28 : 0.42),
            tintOpacity: 0,
            rimOpacity: isDark ? (isClear ? 0.35 : 0.5) : (isClear ? 0.8 : 0.95),
            rimWidth: 1,
            outlineOpacity: isDark ? 0 : 0.03,
            edgeGlowOpacity: isDark ? (isClear ? 0.14 : 0.18) : (isClear ? 0.35 : 0.45),
            edgeBandWidth: 20,
            // Light glass on a white screen needs a visible shadow to lift off it, as the system glass does.
            shadowOpacity: isDark ? 0.3 : (isClear ? 0.06 : 0.12),
            shadowRadius: 16,
            highlightOpacity: isDark ? 0.22 : 0.45,
            pressGlowOpacity: isDark ? 0.08 : 0.12
        )
    }
}

// MARK: - Stretch

/// How interactive glass is pulled toward the finger while pressed — the "liquid" part of liquid glass.
public struct GlassStretch: Equatable {
    public var offset: CGSize
    public var scaleX: CGFloat
    public var scaleY: CGFloat

    public static let none = GlassStretch(offset: .zero, scaleX: 1, scaleY: 1)

    /// Rubber-band stretch for a drag: the glass reaches toward the finger like a drop of liquid. It
    /// grows along the drag (up to ~25 % on small glass, ~20 pt on a wide button) and narrows by half as
    /// much across it. The side away from the finger stays nearly put: the glass stretches, it doesn't
    /// slide. `reach` is how far the finger must go for about two thirds of the full stretch.
    public static func forDrag(_ translation: CGSize, glassSize: CGSize, reach: CGFloat = 40) -> GlassStretch {
        let longSide = max(glassSize.width, glassSize.height)
        guard longSide > 0, reach > 0 else { return .none }
        let maxStretch = min(0.25, 32 / longSide)
        let pullX = rubberBand(translation.width, limit: reach) / reach
        let pullY = rubberBand(translation.height, limit: reach) / reach
        let scaleX = 1 + maxStretch * (abs(pullX) - abs(pullY) * 0.5)
        let scaleY = 1 + maxStretch * (abs(pullY) - abs(pullX) * 0.5)
        // Shift by most of the growth toward the finger, so the far edge barely moves.
        let anchoring: CGFloat = 0.8
        let growX = max(0, scaleX - 1) * glassSize.width / 2 * anchoring
        let growY = max(0, scaleY - 1) * glassSize.height / 2 * anchoring
        return GlassStretch(
            offset: CGSize(width: pullX < 0 ? -growX : growX, height: pullY < 0 ? -growY : growY),
            scaleX: scaleX,
            scaleY: scaleY
        )
    }

    /// Moves less and less the further you pull, and never past `limit`. Responsive at first: a pull
    /// of `limit` points moves the glass ~45 % of the way.
    static func rubberBand(_ value: CGFloat, limit: CGFloat) -> CGFloat {
        guard limit > 0, value != 0 else { return 0 }
        let sign: CGFloat = value < 0 ? -1 : 1
        return sign * limit * (1 - 1 / (abs(value) / limit * 0.8 + 1))
    }
}

// MARK: - Motion

/// The press springs for every glass control below iOS 26, all taken from the tab bar: the glass
/// swells on a 0.3 s spring with a little give and settles back on a 0.38 s spring without a wobble.
public enum GlassMotion {
    /// The label's opacity while pressed: iOS 26 fades a glass button's label to about this.
    public static let pressedLabelOpacity: Double = 0.7

    /// Pressing in (and following the finger), for glass whose long side is `length` points.
    public static func pressIn(length: CGFloat) -> Animation {
        let spring = pressSpring(length: length)
        return .spring(response: spring.response, dampingFraction: spring.damping)
    }

    /// Letting go: the wobble, for glass whose long side is `length` points.
    public static func release(length: CGFloat) -> Animation {
        let spring = releaseSpring(length: length)
        return .spring(response: spring.response, dampingFraction: spring.damping)
    }

    /// (response, damping fraction), for UIKit springs too. The tab bar's own swell (see `lensPress`):
    /// every glass control zooms in at this pace, whatever its size.
    public static func pressSpring(length: CGFloat) -> (response: Double, damping: Double) {
        (0.3, 0.72)
    }

    /// The tab bar's settle (see `lensRelease`): back to size without a wobble.
    public static func releaseSpring(length: CGFloat) -> (response: Double, damping: Double) {
        (0.38, 0.72)
    }

    /// The tab bar's lens motion, shared by every control with a lens (tab bar, segmented control,
    /// toggle, slider): the lens swells out of the thumb quickly with a little give...
    public static var lensPress: Animation { .spring(response: 0.3, dampingFraction: 0.72) }
    /// ...and settles into place without a wobble when the finger lifts.
    public static var lensRelease: Animation { .spring(response: 0.38, dampingFraction: 0.72) }

}
