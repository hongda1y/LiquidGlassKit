// LiquidGlassContainer.swift — iOS 26's `GlassEffectContainer` and `glassEffectUnion` for iOS 16+.

import SwiftUI

/// Glass shapes inside it are drawn together: shapes closer than `spacing` blend into one, like
/// iOS 26's `GlassEffectContainer`.
///
/// ```swift
/// LiquidGlassContainer(spacing: 20) {
///     HStack(spacing: 12) {
///         Button { … } label: { Image(systemName: "pencil") }.liquidGlassButtonStyle(shape: .circle)
///         Button { … } label: { Image(systemName: "trash") }.liquidGlassButtonStyle(shape: .circle)
///     }
/// }
/// ```
///
/// iOS 26+: the system container. Below it (or under `.liquidGlassRendering(.custom)`), the glass views
/// inside report their shapes and the container draws all the glass behind its content. Glass far from
/// any other draws as it does outside a container; only shapes within `spacing` of each other are drawn
/// blended, and only that drawing is redone while they move.
public struct LiquidGlassContainer<Content: View>: View {
    private let spacing: CGFloat?
    private let content: Content

    @Environment(\.liquidGlassRendering) private var rendering

    /// - Parameter spacing: How close shapes get before they blend. `nil`: the system default on
    ///   iOS 26; below it, shapes blend only when they touch.
    public init(spacing: CGFloat? = nil, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            customContainer
        }
        #else
        customContainer
        #endif
    }

    private var customContainer: some View {
        let spacing = max(0, spacing ?? 0)
        return content
            .environment(\.liquidGlassContainerSpacing, spacing)
            .backgroundPreferenceValue(LiquidGlassItemsKey.self) { items in
                GeometryReader { proxy in
                    ContainerGlassView(
                        items: items.map { ResolvedGlassItem($0, in: proxy) },
                        spacing: spacing
                    )
                }
            }
            // Glass in here is drawn here, never again by a container further out.
            .transformPreference(LiquidGlassItemsKey.self) { $0.removeAll() }
    }
}

// MARK: - Union

public extension View {
    /// Glass views with the same `id` (in the same `namespace`) inside a container are drawn as one
    /// shape spanning all of them, like iOS 26's `glassEffectUnion(id:namespace:)`. The shape and glass
    /// come from the first of them. Put it after `.liquidGlassEffect` / the glass button style.
    func liquidGlassEffectUnion<ID: Hashable & Sendable>(id: ID?, namespace: Namespace.ID) -> some View {
        modifier(LiquidGlassUnionModifier(id: id, namespace: namespace))
    }
}

// MARK: - ID and transition

public extension View {
    /// Identifies this glass inside a container, like iOS 26's `glassEffectID(_:in:)`. With the default
    /// `.matchedGeometry` transition, glass with an id grows out of the nearest glass in the container
    /// when it appears and flows back into it when it goes; glass whose id moves to another view moves
    /// there. Animate the change (`withAnimation`) — the glass follows that animation. Put it after
    /// `.liquidGlassEffect` / the glass button style.
    func liquidGlassEffectID<ID: Hashable & Sendable>(_ id: ID?, in namespace: Namespace.ID) -> some View {
        modifier(LiquidGlassIDModifier(id: id, namespace: namespace))
    }

    /// How this glass appears and disappears in a container, like iOS 26's `glassEffectTransition(_:)`.
    func liquidGlassEffectTransition(_ transition: LiquidGlassEffectTransition) -> some View {
        modifier(LiquidGlassTransitionModifier(transition: transition))
    }
}

private struct LiquidGlassIDModifier<ID: Hashable & Sendable>: ViewModifier {
    let id: ID?
    let namespace: Namespace.ID

    @Environment(\.liquidGlassRendering) private var rendering

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            content.glassEffectID(id, in: namespace)
        } else {
            content.environment(\.liquidGlassID, id.map { LiquidGlassUnionKey(id: AnyHashable($0), namespace: namespace) })
        }
        #else
        content.environment(\.liquidGlassID, id.map { LiquidGlassUnionKey(id: AnyHashable($0), namespace: namespace) })
        #endif
    }
}

private struct LiquidGlassTransitionModifier: ViewModifier {
    let transition: LiquidGlassEffectTransition

    @Environment(\.liquidGlassRendering) private var rendering

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            content.glassEffectTransition(systemTransition)
        } else {
            content.environment(\.liquidGlassTransition, transition)
        }
        #else
        content.environment(\.liquidGlassTransition, transition)
        #endif
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var systemTransition: GlassEffectTransition {
        switch transition {
        case .matchedGeometry: return .matchedGeometry
        case .materialize: return .materialize
        case .identity: return .identity
        }
    }
    #endif
}

/// A glass id or union id together with its namespace.
struct LiquidGlassUnionKey: Hashable {
    let id: AnyHashable
    let namespace: Namespace.ID
}

private struct LiquidGlassUnionModifier<ID: Hashable & Sendable>: ViewModifier {
    let id: ID?
    let namespace: Namespace.ID

    @Environment(\.liquidGlassRendering) private var rendering

    private var union: LiquidGlassUnionKey? {
        id.map { LiquidGlassUnionKey(id: AnyHashable($0), namespace: namespace) }
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            content.glassEffectUnion(id: id, namespace: namespace)
        } else {
            content.environment(\.liquidGlassUnion, union)
        }
        #else
        content.environment(\.liquidGlassUnion, union)
        #endif
    }
}

// MARK: - Environment

private struct LiquidGlassContainerSpacingKey: EnvironmentKey {
    static let defaultValue: CGFloat? = nil
}

private struct LiquidGlassUnionEnvironmentKey: EnvironmentKey {
    static let defaultValue: LiquidGlassUnionKey? = nil
}

private struct LiquidGlassIDEnvironmentKey: EnvironmentKey {
    static let defaultValue: LiquidGlassUnionKey? = nil
}

private struct LiquidGlassTransitionEnvironmentKey: EnvironmentKey {
    static let defaultValue: LiquidGlassEffectTransition = .matchedGeometry
}

extension EnvironmentValues {
    /// Set inside a custom-drawn container: glass reports its shape there instead of drawing itself.
    var liquidGlassContainerSpacing: CGFloat? {
        get { self[LiquidGlassContainerSpacingKey.self] }
        set { self[LiquidGlassContainerSpacingKey.self] = newValue }
    }

    var liquidGlassUnion: LiquidGlassUnionKey? {
        get { self[LiquidGlassUnionEnvironmentKey.self] }
        set { self[LiquidGlassUnionEnvironmentKey.self] = newValue }
    }

    var liquidGlassID: LiquidGlassUnionKey? {
        get { self[LiquidGlassIDEnvironmentKey.self] }
        set { self[LiquidGlassIDEnvironmentKey.self] = newValue }
    }

    var liquidGlassTransition: LiquidGlassEffectTransition {
        get { self[LiquidGlassTransitionEnvironmentKey.self] }
        set { self[LiquidGlassTransitionEnvironmentKey.self] = newValue }
    }
}

// MARK: - Items

/// One glass view inside a container, as it reports itself.
struct LiquidGlassItem {
    let bounds: Anchor<CGRect>
    let shape: AnyShape
    let glass: LiquidGlass
    let appearance: GlassAppearance
    let union: LiquidGlassUnionKey?
    let glassID: LiquidGlassUnionKey?
    let transition: LiquidGlassEffectTransition
    /// The press grow and rubber-band stretch, applied around the centre, then the pull.
    let scaleX: CGFloat
    let scaleY: CGFloat
    let offset: CGSize
    let touchPoint: UnitPoint
    let isPressed: Bool
}

struct LiquidGlassItemsKey: PreferenceKey {
    static let defaultValue: [LiquidGlassItem] = []

    static func reduce(value: inout [LiquidGlassItem], nextValue: () -> [LiquidGlassItem]) {
        value.append(contentsOf: nextValue())
    }
}

/// An item placed in the container's coordinates.
struct ResolvedGlassItem {
    /// The layout frame, before the press scale and pull.
    var frame: CGRect
    var shape: AnyShape
    var glass: LiquidGlass
    var appearance: GlassAppearance
    var union: LiquidGlassUnionKey?
    var glassID: LiquidGlassUnionKey?
    var transition: LiquidGlassEffectTransition
    var scaleX: CGFloat
    var scaleY: CGFloat
    var offset: CGSize
    var touchPoint: UnitPoint
    var isPressed: Bool
    /// 0…1: how far the press glow has faded in (animated by the container's layer).
    var pressAmount: Double
    /// 0…1: how much of it is there, while it grows in or flows away (animated by the container's layer).
    var presence: Double = 1

    init(_ item: LiquidGlassItem, in proxy: GeometryProxy) {
        frame = proxy[item.bounds]
        shape = item.shape
        glass = item.glass
        appearance = item.appearance
        union = item.union
        glassID = item.glassID
        transition = item.transition
        scaleX = item.scaleX
        scaleY = item.scaleY
        offset = item.offset
        touchPoint = item.touchPoint
        isPressed = item.isPressed
        pressAmount = item.isPressed ? 1 : 0
    }

    /// Where the glass is drawn, after the press scale and pull.
    var visualFrame: CGRect {
        let width = frame.width * scaleX
        let height = frame.height * scaleY
        return CGRect(
            x: frame.midX - width / 2 + offset.width,
            y: frame.midY - height / 2 + offset.height,
            width: width,
            height: height
        )
    }

    /// The outline in a space whose origin is `origin` (container coordinates).
    func path(relativeTo origin: CGPoint) -> Path {
        let local = shape.path(in: CGRect(origin: .zero, size: frame.size))
        let transform = CGAffineTransform(translationX: -frame.width / 2, y: -frame.height / 2)
            .concatenating(CGAffineTransform(scaleX: scaleX, y: scaleY))
            .concatenating(CGAffineTransform(
                translationX: frame.midX + offset.width - origin.x,
                y: frame.midY + offset.height - origin.y
            ))
        return local.applying(transform)
    }

    /// Items with the same union become one, spanning all their frames; the first one's shape and glass.
    static func applyingUnions(_ items: [ResolvedGlassItem]) -> [ResolvedGlassItem] {
        var result: [ResolvedGlassItem] = []
        var unionIndex: [LiquidGlassUnionKey: Int] = [:]
        for item in items {
            guard let union = item.union else {
                result.append(item)
                continue
            }
            if let index = unionIndex[union] {
                var merged = result[index]
                // Circles joined into one piece are a capsule, as on iOS 26: the first circle's shape
                // over the joined frame was only a small circle in its middle.
                if GlassShapeKind.of(merged.shape, size: merged.frame.size) == .circle {
                    merged.shape = AnyShape(Capsule())
                }
                merged.frame = merged.frame.union(item.frame)
                merged.isPressed = merged.isPressed || item.isPressed
                merged.pressAmount = max(merged.pressAmount, item.pressAmount)
                // A union is one piece of glass: no per-part press stretch.
                merged.scaleX = 1
                merged.scaleY = 1
                merged.offset = .zero
                result[index] = merged
            } else {
                unionIndex[union] = result.count
                result.append(item)
            }
        }
        return result
    }
}

extension ResolvedGlassItem {
    /// Every value given directly (tests, and anything that builds items without a preference).
    init(
        frame: CGRect, shape: AnyShape, glass: LiquidGlass, appearance: GlassAppearance,
        union: LiquidGlassUnionKey?, glassID: LiquidGlassUnionKey?, transition: LiquidGlassEffectTransition,
        scaleX: CGFloat, scaleY: CGFloat, offset: CGSize, touchPoint: UnitPoint,
        isPressed: Bool, pressAmount: Double, presence: Double = 1
    ) {
        self.frame = frame
        self.shape = shape
        self.glass = glass
        self.appearance = appearance
        self.union = union
        self.glassID = glassID
        self.transition = transition
        self.scaleX = scaleX
        self.scaleY = scaleY
        self.offset = offset
        self.touchPoint = touchPoint
        self.isPressed = isPressed
        self.pressAmount = pressAmount
        self.presence = presence
    }
}
