// CustomGlassBackground.swift — the layered glass drawn below iOS 26 (or when `.custom` is chosen).

import SwiftUI

/// Layers, back to front: outer shadow · partial blur · surface (sheen fill, tint, edge glow, rim) ·
/// press glow · touch light.
///
/// Speed: the shadow and the surface never change while you scroll, so each is drawn once into a
/// bitmap (`drawingGroup`) instead of being recomposited with masks and blurs every frame. The edge
/// glow is built from stacked strokes, not a live blur. Only the system blur samples what's behind.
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
            BarButtonGlass(shape: shape, isDark: colorScheme == .dark, isPressed: isTouching)
                .allowsHitTesting(false)
        } else {
            layeredGlass
        }
    }

    /// Whether the shape is a capsule or circle, so the blur can round itself (see `PartialBlurView`).
    private var isCapsuleShape: Bool {
        guard size.width > 0, size.height > 0 else { return false }
        let rect = CGRect(origin: .zero, size: size)
        let path = shape.path(in: rect)
        return path == Capsule().path(in: rect) || path == Circle().path(in: rect)
    }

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

    private var layeredGlass: some View {
        ZStack {
            if appearance.usesLiveBlur {
                PartialBlurView(style: blurStyle, intensity: appearance.blurIntensity, isCapsule: isCapsuleShape)
            }
            GlassSurface(
                shape: shape,
                appearance: appearance,
                tint: tintStyle,
                band: GlassAppearance.edgeBand(for: size, preferred: appearance.edgeBandWidth)
            )
            .drawingGroup()
            if glass.isInteractive {
                shape
                    .fill(Color.white.opacity(appearance.pressGlowOpacity))
                    .opacity(isTouching ? 1 : 0)
                touchLight
            }
        }
        .clipShape(shape)
        .background(
            GlassShadow(shape: shape, opacity: appearance.shadowOpacity, radius: appearance.shadowRadius)
        )
        .allowsHitTesting(false)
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
