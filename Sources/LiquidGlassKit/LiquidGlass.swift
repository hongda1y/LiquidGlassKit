// LiquidGlass.swift — the glass description, shaped like iOS 26's `Glass`.

import SwiftUI

/// Describes a piece of glass: its variant, an optional tint and whether it reacts to touch.
///
/// Mirrors iOS 26's `Glass` so call sites read the same on every iOS version:
/// `.regular`, `.clear`, `.identity`, `.tint(_:)`, `.interactive(_:)`.
public struct LiquidGlass: Equatable {
    public enum Variant: Equatable, Sendable {
        /// Frosted glass that keeps text on it readable.
        case regular
        /// Mostly see-through glass for busy, colourful backgrounds.
        case clear
        /// No glass at all — handy for switching the effect off without changing the layout.
        case identity
    }

    public var variant: Variant
    public var tintColor: Color?
    public var isInteractive: Bool
    /// Tinted with the environment's `.tint(…)` instead of `tintColor` (prominent glass buttons).
    /// Only the custom renderer can read it; the system glass ignores it.
    var usesEnvironmentTint = false
    /// Drawn like the bar's back circle (`BarButtonGlass`) instead of the layered glass, so every
    /// bar button below iOS 26 looks the same. Set by `.liquidGlassToolbarButton()`.
    var usesBarLook = false
    /// Below iOS 26: whether the glass blurs what's behind it live. `nil` lets the place decide: glass
    /// buttons are static (a frosted fill, no blur: they're small, many and the costliest part of the
    /// custom glass), everything else blurs. The system glass on iOS 26 ignores it.
    var usesLiveBlur: Bool?
    /// Below iOS 26: whether the glass casts its soft shadow. Off for glass whose edges sit off-screen
    /// (sheets), where the shadow is never seen but would still be drawn.
    var castsShadow = true
    /// Below iOS 26 and on glass buttons: only the tint, as a flat fill — no rim, edge glow, outline,
    /// shadow or frost. The press zoom, stretch and light stay. iOS 26's alert buttons look like this.
    var isFlat = false

    /// Whether the glass is tinted at all, by a colour or by the environment's tint.
    var isTinted: Bool { tintColor != nil || usesEnvironmentTint }

    public init(variant: Variant = .regular, tintColor: Color? = nil, isInteractive: Bool = false) {
        self.variant = variant
        self.tintColor = tintColor
        self.isInteractive = isInteractive
    }

    public static var regular: LiquidGlass { LiquidGlass(variant: .regular) }
    public static var clear: LiquidGlass { LiquidGlass(variant: .clear) }
    public static var identity: LiquidGlass { LiquidGlass(variant: .identity) }

    /// Returns a copy tinted with `color` (`nil` removes the tint).
    public func tint(_ color: Color?) -> LiquidGlass {
        var copy = self
        copy.tintColor = color
        return copy
    }

    /// Below iOS 26: `false` draws a static frosted fill instead of blurring what's behind the glass, which
    /// is much cheaper (no live blur pass). Glass buttons are static unless they ask for `liveBlur(true)`;
    /// other glass blurs unless it asks for `liveBlur(false)`. No effect on iOS 26's system glass.
    public func liveBlur(_ isOn: Bool = true) -> LiquidGlass {
        var copy = self
        copy.usesLiveBlur = isOn
        return copy
    }

    /// Glass placed on a button: static unless the caller chose.
    var resolvedForButton: LiquidGlass {
        var copy = self
        if copy.usesLiveBlur == nil { copy.usesLiveBlur = false }
        return copy
    }

    /// A flat fill of the tint (see `isFlat`).
    func flat() -> LiquidGlass {
        var copy = self
        copy.isFlat = true
        copy.usesLiveBlur = false
        copy.castsShadow = false
        return copy
    }

    /// Returns a copy that grows and lights up under the finger while pressed.
    public func interactive(_ isEnabled: Bool = true) -> LiquidGlass {
        var copy = self
        copy.isInteractive = isEnabled
        return copy
    }
}

#if compiler(>=6.2)
@available(iOS 26.0, *)
extension LiquidGlass {
    /// The system glass this description maps to on iOS 26 and later.
    var nativeGlass: Glass {
        var glass: Glass
        switch variant {
        case .regular: glass = .regular
        case .clear: glass = .clear
        case .identity: glass = .identity
        }
        if let tintColor {
            glass = glass.tint(tintColor)
        }
        return glass.interactive(isInteractive)
    }
}
#endif

// MARK: - Rendering choice

/// Which renderer draws the glass.
public enum LiquidGlassRendering: Equatable, Sendable {
    /// System glass on iOS 26 and later, the custom glass below it.
    case automatic
    /// Always the custom glass — use it to compare the two on an iOS 26 device or simulator.
    case custom
}

private struct LiquidGlassRenderingKey: EnvironmentKey {
    static let defaultValue: LiquidGlassRendering = .automatic
}

public extension EnvironmentValues {
    var liquidGlassRendering: LiquidGlassRendering {
        get { self[LiquidGlassRenderingKey.self] }
        set { self[LiquidGlassRenderingKey.self] = newValue }
    }
}

public extension View {
    /// Picks the glass renderer for this view and everything inside it.
    func liquidGlassRendering(_ rendering: LiquidGlassRendering) -> some View {
        environment(\.liquidGlassRendering, rendering)
    }
}
