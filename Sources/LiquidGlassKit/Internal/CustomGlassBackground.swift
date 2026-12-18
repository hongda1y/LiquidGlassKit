// CustomGlassBackground.swift — the layered glass drawn below iOS 26 (or when `.custom` is chosen).

import SwiftUI

/// Layers, back to front: outer shadow · partial blur · surface (sheen fill, tint, edge glow, rim) ·
/// press glow · touch light.
///
/// Speed: nothing is masked. For capsules, circles and rounded rectangles (almost all glass) UIKit
/// rounds the blur itself and the shadow is a cached image stretched to size (`GlassShadowImage`), so
/// resizing glass draws nothing new. The surface is clipped inside its own bitmap (`drawingGroup`),
/// built from stacked strokes, not a live blur. Only the system blur samples what's behind, and static
/// glass (`LiquidGlass.liveBlur(false)`) has none.
struct CustomGlassBackground<S: Shape>: View {
    let glass: LiquidGlass
    let shape: S
    let appearance: GlassAppearance
    let colorScheme: ColorScheme
    /// The glass's size, measured once by the modifier.
    let size: CGSize
    /// Where the finger is (or last was).
    let touchPoint: UnitPoint
    /// Whether a finger is down; the press glow and touch light fade with this.
    let isTouching: Bool

    var body: some View {
        if !appearance.isVisible {
            Color.clear
        } else if appearance.usesSolidFallback {
            solidFallback
        } else if glass.usesBarLook {
            BarButtonGlass(shape: shape, isDark: colorScheme == .dark, isPressed: isTouching, size: size, kind: kind)
                .allowsHitTesting(false)
        } else {
            layeredGlass
        }
    }

    /// The outline's kind: known kinds need no masks (see the type's note).
    private var kind: GlassShapeKind { GlassShapeKind.of(shape, size: size) }

    // MARK: Solid (Reduce Transparency)

    private var solidFallback: some View {
        ZStack {
            shape.fill(Color(uiColor: .secondarySystemBackground))
            if let tint = tintStyle {
                shape.fill(tint)
            }
            shape.stroke(Color.primary.opacity(0.2), lineWidth: appearance.rimWidth * 2)
        }
        .clipShape(shape)
    }

    // MARK: Layered glass

    @ViewBuilder
    private var layeredGlass: some View {
        let kind = self.kind
        if kind.isKnown {
            glassLayers(kind: kind)
                .background(GlassShadowImageView(
                    kind: kind, size: size, opacity: appearance.shadowOpacity, radius: appearance.shadowRadius
                ))
                .allowsHitTesting(false)
        } else {
            // Any other outline: the blur needs SwiftUI's clip.
            glassLayers(kind: kind)
                .clipShape(shape)
                .background {
                    if appearance.shadowOpacity > 0 {
                        GlassShadow(shape: shape, opacity: appearance.shadowOpacity, radius: appearance.shadowRadius)
                    }
                }
                .allowsHitTesting(false)
        }
    }

    private func glassLayers(kind: GlassShapeKind) -> some View {
        ZStack {
            if appearance.usesLiveBlur {
                PartialBlurView(style: blurStyle, intensity: appearance.blurIntensity, outline: kind)
            }
            GlassSurface(
                shape: shape,
                appearance: appearance,
                tint: tintStyle,
                band: GlassAppearance.edgeBand(for: size, preferred: appearance.edgeBandWidth)
            )
            // Clipped inside the bitmap: the half of each stroke outside the outline goes, with no mask.
            .clipShape(shape)
            .drawingGroup()
            if glass.isInteractive {
                shape
                    .fill(Color.white.opacity(appearance.pressGlowOpacity))
                    .opacity(isTouching ? 1 : 0)
                touchLight
            }
        }
    }

    /// The tint colour, or the environment's `.tint(…)` for prominent buttons.
    private var tintStyle: AnyShapeStyle? {
        if let color = glass.tintColor {
            return AnyShapeStyle(color)
        }
        return glass.usesEnvironmentTint ? AnyShapeStyle(.tint) : nil
    }

    private var blurStyle: UIBlurEffect.Style {
        // `.light` blurs without the grey cast of the system materials, which made light glass look muddy.
        colorScheme == .dark ? .systemUltraThinMaterialDark : .light
    }

    @ViewBuilder
    private var touchLight: some View {
        if size.width > 0, size.height > 0 {
            // The gradient itself is never animated (SwiftUI logs "Invalid sample AnimatableData"
            // when a radial gradient is re-targeted mid-animation); only its opacity is.
            RadialGradient(
                colors: [.white.opacity(appearance.highlightOpacity), .white.opacity(0)],
                center: touchPoint,
                startRadius: 0,
                endRadius: max(size.width, size.height) * 0.6
            )
            .transaction { $0.animation = nil }
            // Clipped inside its own bitmap (redrawn only while a finger moves), not by a mask.
            .clipShape(shape)
            .drawingGroup()
            .opacity(isTouching ? 1 : 0)
        }
    }
}

// MARK: - Surface

/// Edge glow layers as (share of the band, share of the glow), from the widest, faintest to the narrowest.
let edgeGlowLayers: [(width: CGFloat, opacity: Double)] = [
    (1.0, 0.25), (0.65, 0.3), (0.35, 0.35), (0.15, 0.4)
]

/// Everything on the glass that doesn't move: sheen fill, tint, edge glow, rim and outline.
private struct GlassSurface<S: Shape>: View {
    let shape: S
    let appearance: GlassAppearance
    let tint: AnyShapeStyle?
    let band: CGFloat

    var body: some View {
        ZStack {
            sheenFill
            if let tint {
                shape.fill(tint).opacity(appearance.tintOpacity)
            }
            edgeGlow
            rim
            // Strokes are centred on the outline and clipped by the glass, so half of each shows.
            shape.stroke(Color.black.opacity(appearance.outlineOpacity), lineWidth: 1)
        }
    }

    /// Slightly stronger at the top than the bottom, like light falling on a curved surface.
    private var sheenFill: some View {
        let base = Color(white: appearance.fillWhite)
        return shape.fill(
            LinearGradient(
                colors: [
                    base.opacity(min(1, appearance.fillOpacity * 1.4)),
                    base.opacity(appearance.fillOpacity * 0.7)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    /// A soft bright band inside the edge, brightest top-left and bottom-right, like light bent by a
    /// lens. Four stacked strokes, narrowest brightest, give a blur-like falloff without a blur.
    private var edgeGlow: some View {
        ZStack {
            ForEach(Array(edgeGlowLayers.enumerated()), id: \.offset) { layer in
                shape.stroke(
                    diagonalGradient(peak: appearance.edgeGlowOpacity * layer.element.opacity, middle: 0.2),
                    lineWidth: band * layer.element.width
                )
            }
        }
    }

    /// The specular edge: bright top-left, a second highlight bottom-right, almost nothing on the sides.
    private var rim: some View {
        shape.stroke(
            diagonalGradient(peak: appearance.rimOpacity, middle: 0.12),
            lineWidth: appearance.rimWidth * 2
        )
    }

    private func diagonalGradient(peak: Double, middle: Double) -> LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .white.opacity(peak), location: 0),
                .init(color: .white.opacity(peak * middle), location: 0.4),
                .init(color: .white.opacity(peak * middle), location: 0.6),
                .init(color: .white.opacity(peak * 0.65), location: 1)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Shadow

/// A soft shadow only outside the shape (so it never shows through the see-through glass), drawn
/// once into a bitmap. The bitmap is padded so the shadow isn't cut off at the glass's edge.
struct GlassShadow<S: Shape>: View {
    let shape: S
    let opacity: Double
    let radius: CGFloat

    var body: some View {
        let padding = radius * 2
        ZStack {
            shape
                .fill(Color.black)
                .shadow(color: .black.opacity(opacity), radius: radius, x: 0, y: 4)
            shape
                .fill(Color.black)
                .blendMode(.destinationOut)
        }
        .padding(padding)
        .drawingGroup()
        .padding(-padding)
    }
}
