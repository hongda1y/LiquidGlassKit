// ContainerGlassView.swift — draws all the glass of a LiquidGlassContainer, blending close shapes.

import SwiftUI

/// The container's glass, behind its content.
struct ContainerGlassView: View {
    let items: [ResolvedGlassItem]
    let spacing: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @State private var store = GlassSlotStore()

    var body: some View {
        let visible = ResolvedGlassItem.applyingUnions(items).filter { $0.appearance.isVisible }
        let _ = store.update(with: visible)
        ContainerGlassLayer(
            slots: store.slots,
            layoutVersion: store.layoutVersion,
            spacing: spacing,
            colorScheme: colorScheme
        )
    }
}

/// Glass views report where they end up, not where they are mid-animation, so this layer animates
/// every slot's frame, press scale, pull, press and presence itself (`animatableData`), and works out
/// which shapes blend from the in-between frames on every frame: shapes blend as they come together,
/// come apart as they separate, and new glass flows out of the glass it grows from.
///
/// Speed: one blur view for the whole container (masked to the glass), one canvas for the shadow and
/// one for the surface, each drawn on the GPU and only when something moves. Shapes on their own are
/// drawn from their outline; only blended shapes go through the blurred field.
private struct ContainerGlassLayer: View, Animatable {
    let slots: [GlassSlot]
    let layoutVersion: Int
    let spacing: CGFloat
    let colorScheme: ColorScheme
    var animatableData: GlassItemVector

    init(slots: [GlassSlot], layoutVersion: Int, spacing: CGFloat, colorScheme: ColorScheme) {
        self.slots = slots
        self.layoutVersion = layoutVersion
        self.spacing = spacing
        self.colorScheme = colorScheme
        animatableData = GlassItemVector(slots: slots, layoutVersion: layoutVersion)
    }

    var body: some View {
        let items = animatableData.items(for: slots, layoutVersion: layoutVersion)
        if let first = items.first {
            let sigma = GlassField.blurRadius(forSpacing: spacing)
            let appearance = first.appearance
            let padding = max(sigma * 3, appearance.shadowRadius * 2) + 4
            let bounds = items.dropFirst()
                .reduce(first.visualFrame) { $0.union($1.visualFrame) }
                .insetBy(dx: -padding, dy: -padding)
            let clusters = GlassField.clusters(items.map(\.visualFrame), spacing: spacing).map { indices in
                GlassCluster(items: indices.map { items[$0] }, origin: bounds.origin, sigma: sigma)
            }
            ZStack {
                GlassClusterShadow(clusters: clusters, appearance: appearance)
                if !appearance.usesSolidFallback, appearance.usesLiveBlur {
                    PartialBlurView(
                        style: colorScheme == .dark ? .systemUltraThinMaterialDark : .light,
                        intensity: appearance.blurIntensity
                    )
                    .mask(GlassSilhouette(clusters: clusters).drawingGroup())
                }
                GlassClusterSurface(clusters: clusters, appearance: appearance, colorScheme: colorScheme)
                    .drawingGroup()
            }
            .frame(width: bounds.width, height: bounds.height)
            .position(x: bounds.midX, y: bounds.midY)
            // This layer moves by its own animatableData; nothing inside animates again.
            .transaction { $0.animation = nil }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Clusters

/// Glass shapes drawn as one: a single shape, or several close ones blended through the field.
struct GlassCluster {
    let items: [ResolvedGlassItem]
    /// Each item's outline, in the layer's coordinates.
    let paths: [Path]
    /// The cluster's outer frame, in the layer's coordinates.
    let frame: CGRect
    let sigma: CGFloat

    init(items: [ResolvedGlassItem], origin: CGPoint, sigma: CGFloat) {
        self.items = items
        paths = items.map { $0.path(relativeTo: origin) }
        frame = items.dropFirst()
            .reduce(items[0].visualFrame) { $0.union($1.visualFrame) }
            .offsetBy(dx: -origin.x, dy: -origin.y)
        self.sigma = sigma
    }

    var isBlended: Bool { items.count > 1 }

    /// Fills the outline: the shape itself, or the cut field for blended shapes.
    func fillOutline(in context: GraphicsContext, with shading: GraphicsContext.Shading) {
        fillBand(in: context, depth: nil, with: shading)
    }

    /// Fills the band from the outline to `depth` points inside it (`nil`: the whole shape).
    func fillBand(in context: GraphicsContext, depth: CGFloat?, with shading: GraphicsContext.Shading) {
        if isBlended {
            fillFieldBand(in: context, depth: depth, with: shading)
        } else if let path = paths.first {
            var single = context
            single.opacity *= items[0].presence
            if let depth {
                // A stroke centred on the outline, clipped to the shape: `depth` of it shows inside.
                single.clip(to: path)
                single.stroke(path, with: shading, lineWidth: depth * 2)
            } else {
                single.fill(path, with: shading)
            }
        }
    }

    private func fillFieldBand(in context: GraphicsContext, depth: CGFloat?, with shading: GraphicsContext.Shading) {
        let upper = depth.map { GlassField.level(atDepth: $0, sigma: sigma) } ?? 1
        context.drawLayer { layer in
            layer.drawLayer { field in
                // Applied last to first: blur, cut at the outline (and the band's inner edge), then
                // soften the cut's stair-steps.
                field.addFilter(.blur(radius: 0.6))
                field.addFilter(.alphaThreshold(min: GlassField.edgeLevel, max: upper, color: .black))
                field.addFilter(.blur(radius: sigma))
                // Glass growing in or flowing away adds less to the field, so it swells out of (or
                // sinks into) the glass next to it.
                for (path, item) in zip(paths, items) {
                    field.fill(path, with: .color(.black.opacity(item.presence)))
                }
            }
            layer.blendMode = .sourceIn
            layer.fill(Path(frame.insetBy(dx: -sigma * 3, dy: -sigma * 3)), with: shading)
        }
    }
}

// MARK: - Silhouette (the blur's mask)

private struct GlassSilhouette: View {
    let clusters: [GlassCluster]

    var body: some View {
        Canvas { context, _ in
            for cluster in clusters {
                cluster.fillOutline(in: context, with: .color(.black))
            }
        }
    }
}

// MARK: - Shadow

/// A soft shadow outside the glass only, so it never shows through it.
private struct GlassClusterShadow: View {
    let clusters: [GlassCluster]
    let appearance: GlassAppearance

    var body: some View {
        Canvas { context, _ in
            context.drawLayer { layer in
                layer.drawLayer { shadow in
                    shadow.addFilter(.blur(radius: appearance.shadowRadius / 2))
                    shadow.translateBy(x: 0, y: 4)
                    for cluster in clusters {
                        for (path, item) in zip(cluster.paths, cluster.items) {
                            shadow.fill(path, with: .color(.black.opacity(appearance.shadowOpacity * item.presence)))
                        }
                    }
                }
                layer.blendMode = .destinationOut
                for cluster in clusters {
                    cluster.fillOutline(in: layer, with: .color(.black))
                }
            }
        }
        .drawingGroup()
    }
}

// MARK: - Surface

/// Sheen fill, tints, edge glow, rim and the press light — the same layers as `CustomGlassBackground`,
/// drawn along each cluster's outline.
private struct GlassClusterSurface: View {
    let clusters: [GlassCluster]
    let appearance: GlassAppearance
    let colorScheme: ColorScheme

    var body: some View {
        Canvas { context, _ in
            for cluster in clusters {
                drawSurface(of: cluster, in: context)
                drawPress(of: cluster, in: context)
            }
        }
    }

    private func drawSurface(of cluster: GlassCluster, in context: GraphicsContext) {
        let frame = cluster.frame
        if appearance.usesSolidFallback {
            cluster.fillOutline(in: context, with: .color(Color(uiColor: .secondarySystemBackground)))
        } else {
            let base = Color(white: appearance.fillWhite)
            let sheen = Gradient(colors: [
                base.opacity(min(1, appearance.fillOpacity * 1.4)),
                base.opacity(appearance.fillOpacity * 0.7)
            ])
            cluster.fillOutline(
                in: context,
                with: .linearGradient(sheen, startPoint: CGPoint(x: frame.midX, y: frame.minY),
                                      endPoint: CGPoint(x: frame.midX, y: frame.maxY))
            )
        }
        drawTints(of: cluster, in: context)
        if appearance.usesSolidFallback {
            cluster.fillBand(in: context, depth: appearance.rimWidth, with: .color(.primary.opacity(0.2)))
            return
        }
        let band = GlassAppearance.edgeBand(for: frame.size, preferred: appearance.edgeBandWidth)
        for layer in edgeGlowLayers {
            cluster.fillBand(
                in: context,
                depth: band * layer.width / 2,
                with: diagonal(peak: appearance.edgeGlowOpacity * layer.opacity, middle: 0.2, in: frame)
            )
        }
        cluster.fillBand(in: context, depth: appearance.rimWidth,
                         with: diagonal(peak: appearance.rimOpacity, middle: 0.12, in: frame))
        if !cluster.isBlended, appearance.outlineOpacity > 0 {
            cluster.fillBand(in: context, depth: 0.5, with: .color(.black.opacity(appearance.outlineOpacity)))
        }
    }

    /// Each tint over its own shapes; tinted shapes that blend share one tinted outline.
    private func drawTints(of cluster: GlassCluster, in context: GraphicsContext) {
        var groups: [(tint: GlassTint, indices: [Int])] = []
        for (index, item) in cluster.items.enumerated() {
            guard let tint = GlassTint(item.glass) else { continue }
            if let groupIndex = groups.firstIndex(where: { $0.tint == tint }) {
                groups[groupIndex].indices.append(index)
            } else {
                groups.append((tint, [index]))
            }
        }
        for group in groups {
            let tinted = GlassCluster(
                items: group.indices.map { cluster.items[$0] },
                paths: group.indices.map { cluster.paths[$0] },
                frame: cluster.frame,
                sigma: cluster.sigma
            )
            var layer = context
            layer.opacity = appearance.usesSolidFallback ? 1 : appearance.tintOpacity
            tinted.fillOutline(in: layer, with: group.tint.shading)
        }
    }

    /// The press glow and the light under the finger, on each pressed shape.
    private func drawPress(of cluster: GlassCluster, in context: GraphicsContext) {
        for (item, path) in zip(cluster.items, cluster.paths) where item.glass.isInteractive && item.pressAmount > 0 {
            var pressed = context
            pressed.clip(to: path)
            pressed.opacity = item.pressAmount * item.presence
            pressed.fill(path, with: .color(.white.opacity(appearance.pressGlowOpacity)))
            let rect = path.boundingRect
            let center = CGPoint(x: rect.minX + rect.width * item.touchPoint.x,
                                 y: rect.minY + rect.height * item.touchPoint.y)
            pressed.fill(path, with: .radialGradient(
                Gradient(colors: [.white.opacity(appearance.highlightOpacity), .white.opacity(0)]),
                center: center,
                startRadius: 0,
                endRadius: max(rect.width, rect.height) * 0.6
            ))
        }
    }

    /// Bright top-left, a second highlight bottom-right, almost nothing on the sides.
    private func diagonal(peak: Double, middle: Double, in frame: CGRect) -> GraphicsContext.Shading {
        .linearGradient(
            Gradient(stops: [
                .init(color: .white.opacity(peak), location: 0),
                .init(color: .white.opacity(peak * middle), location: 0.4),
                .init(color: .white.opacity(peak * middle), location: 0.6),
                .init(color: .white.opacity(peak * 0.65), location: 1)
            ]),
            startPoint: CGPoint(x: frame.minX, y: frame.minY),
            endPoint: CGPoint(x: frame.maxX, y: frame.maxY)
        )
    }
}

extension GlassCluster {
    init(items: [ResolvedGlassItem], paths: [Path], frame: CGRect, sigma: CGFloat) {
        self.items = items
        self.paths = paths
        self.frame = frame
        self.sigma = sigma
    }
}

/// A shape's tint: a colour, or the environment's `.tint(…)` (prominent glass buttons).
private enum GlassTint: Equatable {
    case color(Color)
    case environment

    init?(_ glass: LiquidGlass) {
        if let color = glass.tintColor {
            self = .color(color)
        } else if glass.usesEnvironmentTint {
            self = .environment
        } else {
            return nil
        }
    }

    var shading: GraphicsContext.Shading {
        switch self {
        case .color(let color): return .color(color)
        case .environment: return .style(.tint)
        }
    }
}
