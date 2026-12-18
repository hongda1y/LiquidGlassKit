// LiquidGlassEffect.swift — the public `.liquidGlassEffect(_:in:)` modifier.

import SwiftUI

public extension View {
    /// Puts liquid glass behind this view, in a capsule.
    ///
    /// System glass on iOS 26 and later; a custom glass built from public API on iOS 16–25.
    func liquidGlassEffect(_ glass: LiquidGlass = .regular) -> some View {
        modifier(GlassEffectModifier(glass: glass, shape: Capsule()))
    }

    /// Puts liquid glass behind this view, in `shape`.
    func liquidGlassEffect<S: Shape>(_ glass: LiquidGlass = .regular, in shape: S) -> some View {
        modifier(GlassEffectModifier(glass: glass, shape: shape))
    }
}

struct GlassEffectModifier<S: Shape>: ViewModifier {
    let glass: LiquidGlass
    let shape: S
    /// Set by glass buttons: the press comes from the button (`isPressed`), not from a drag gesture,
    /// so the glass never competes with scrolling; always the custom renderer.
    var buttonPress: Bool?
    /// Set by glass buttons: how far the finger has moved since the press began (`GlassTouchTracker`),
    /// for the same rubber-band pull as touch-driven glass.
    var buttonDrag: CGSize?
    /// Set by glass buttons: where the finger is over the glass, for the light.
    var buttonTouchPoint: UnitPoint?

    // Written out because the private @State properties make the memberwise init file-private.
    init(
        glass: LiquidGlass,
        shape: S,
        buttonPress: Bool? = nil,
        buttonDrag: CGSize? = nil,
        buttonTouchPoint: UnitPoint? = nil
    ) {
        self.glass = glass
        self.shape = shape
        self.buttonPress = buttonPress
        self.buttonDrag = buttonDrag
        self.buttonTouchPoint = buttonTouchPoint
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.liquidGlassRendering) private var rendering
    /// Inside a custom-drawn `LiquidGlassContainer`: report the shape there instead of drawing it.
    @Environment(\.liquidGlassContainerSpacing) private var containerSpacing
    @Environment(\.liquidGlassUnion) private var union
    @Environment(\.liquidGlassID) private var glassID
    @Environment(\.liquidGlassTransition) private var transition

    @State private var size: CGSize = .zero
    /// Where the finger is. Updated without animation, so the light jumps with the finger.
    @State private var touchPoint: UnitPoint = .center
    /// Whether a finger is down. Animated: the light and glow fade, they never slide.
    @State private var isTouching = false
    /// The rubber-band pull toward the finger.
    @State private var stretch: GlassStretch = .none

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic, buttonPress == nil {
            content.glassEffect(glass.nativeGlass, in: shape)
        } else {
            customGlass(content)
        }
        #else
        customGlass(content)
        #endif
    }

    private func customGlass(_ content: Content) -> some View {
        let appearance = GlassAppearance.resolve(
            for: glass,
            colorScheme: colorScheme,
            increasedContrast: contrast == .increased,
            reduceTransparency: reduceTransparency
        )
        let isPressed = glass.isInteractive && (buttonPress ?? isTouching)
        let pressScale = isPressed ? GlassAppearance.pressedScale(for: size) : 1
        let isInContainer = containerSpacing != nil
        let stretch = currentStretch
        let touchPoint = buttonTouchPoint ?? self.touchPoint
        return content
            .background {
                if !isInContainer {
                    CustomGlassBackground(
                        glass: glass,
                        shape: shape,
                        appearance: appearance,
                        colorScheme: colorScheme,
                        size: size,
                        touchPoint: touchPoint,
                        isTouching: isPressed
                    )
                    // Only the glass stretches; the label just zooms and rides along (as on iOS 26),
                    // instead of being squashed with it.
                    .scaleEffect(x: stretch.scaleX, y: stretch.scaleY)
                }
            }
            .anchorPreference(key: LiquidGlassItemsKey.self, value: .bounds) { bounds in
                guard isInContainer else { return [] }
                return [containerItem(bounds: bounds, appearance: appearance, pressScale: pressScale,
                                      stretch: stretch, isPressed: isPressed)]
            }
            .background(SizeReader(size: $size))
            .contentShape(shape)
            .scaleEffect(isInContainer
                         ? CGSize(width: pressScale * stretch.scaleX, height: pressScale * stretch.scaleY)
                         : CGSize(width: pressScale, height: pressScale))
            .offset(stretch.offset)
            .simultaneousGesture(pressGesture, including: glass.isInteractive && buttonPress == nil ? .all : .subviews)
    }

    /// This glass as the container draws it: the layout frame plus the scale and pull applied to it.
    private func containerItem(
        bounds: Anchor<CGRect>, appearance: GlassAppearance, pressScale: CGFloat, stretch: GlassStretch,
        isPressed: Bool
    ) -> LiquidGlassItem {
        LiquidGlassItem(
            bounds: bounds,
            shape: AnyShape(shape),
            glass: glass,
            appearance: appearance,
            union: union,
            glassID: glassID,
            transition: transition,
            scaleX: pressScale * stretch.scaleX,
            scaleY: pressScale * stretch.scaleY,
            offset: stretch.offset,
            touchPoint: buttonTouchPoint ?? touchPoint,
            isPressed: isPressed
        )
    }

    /// A button's pull comes from its tracked drag; other interactive glass pulls with its own gesture.
    private var currentStretch: GlassStretch {
        guard let buttonDrag, glass.isInteractive else { return stretch }
        return GlassStretch.forDrag(buttonDrag, glassSize: size)
    }

    private var pressGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    touchPoint = GlassAppearance.unitPoint(for: value.location, in: size)
                }
                withAnimation(GlassMotion.pressIn(length: max(size.width, size.height))) {
                    isTouching = true
                    stretch = GlassStretch.forDrag(value.translation, glassSize: size)
                }
            }
            .onEnded { _ in
                // Springs back with a small wobble; the light fades where the finger left it.
                withAnimation(GlassMotion.release(length: max(size.width, size.height))) {
                    isTouching = false
                    stretch = .none
                }
            }
    }
}

/// Reports the size of the view it sits behind.
struct SizeReader: View {
    @Binding var size: CGSize

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .onAppear { size = proxy.size }
                .onChange(of: proxy.size) { newSize in size = newSize }
        }
    }
}

// MARK: - Transition

public extension AnyTransition {
    /// Glass that grows in from a blur, like iOS 26's `.materialize`.
    static var liquidGlassMaterialize: AnyTransition {
        .modifier(
            active: MaterializeModifier(progress: 0),
            identity: MaterializeModifier(progress: 1)
        )
    }
}

private struct MaterializeModifier: ViewModifier {
    let progress: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(0.85 + 0.15 * progress)
            .blur(radius: (1 - progress) * 8)
            .opacity(Double(progress))
    }
}

// MARK: - Scroll edge

/// A soft blur at the bottom edge of the screen, behind a floating tab bar, like iOS 26's scroll edge
/// effect: content scrolling toward the bar blurs and fades into the background instead of showing
/// sharp edges around the glass.
///
/// Place it at the bottom of the screen, behind the bar; it ignores the bottom safe area so it reaches
/// the screen edge. It never takes touches.
///
/// iOS 26+: draws nothing (it still takes `height` in layout); the system's own scroll edge effect
/// does this under its bars. Below it (or under `.liquidGlassRendering(.custom)`): the blur band.
public struct LiquidGlassScrollEdge: View {
    private let height: CGFloat

    @Environment(\.liquidGlassRendering) private var rendering
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// - Parameter height: The band's height above the bottom safe area, which it also covers.
    public init(height: CGFloat) {
        self.height = height
    }

    public var body: some View {
        // The band holds `height` in layout; the effect is drawn as its background, which can reach
        // past the home indicator to the screen edge (a fixed-height frame can't grow into the safe area).
        Color.clear
            .frame(height: height)
            .background(alignment: .top) {
                if !usesSystemEdge {
                    effect.ignoresSafeArea(.container, edges: .bottom)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// iOS 26's system scroll edge effect takes over.
    private var usesSystemEdge: Bool {
        if #available(iOS 26.0, *), rendering == .automatic { return true }
        return false
    }

    private var effect: some View {
        ZStack {
            if !reduceTransparency {
                // The blur fades in from the band's top, so there is no visible line where it starts.
                PartialBlurView(style: colorScheme == .dark ? .systemThinMaterialDark : .systemThinMaterialLight,
                                intensity: 1)
                    .mask(Self.fade(stops: [(0, 0), (0.4, 0.8), (1, 1)]))
            }
            // A light wash of the background colour, strongest at the screen edge, like the system.
            // A gradient of the colour itself, not a masked colour: no extra drawing pass.
            LinearGradient(
                colors: [Color(uiColor: .systemBackground).opacity(0),
                         Color(uiColor: .systemBackground).opacity(reduceTransparency ? 0.9 : 0.5)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    /// A top-to-bottom opacity ramp.
    private static func fade(stops: [(location: CGFloat, opacity: Double)]) -> LinearGradient {
        LinearGradient(
            stops: stops.map { Gradient.Stop(color: .black.opacity($0.opacity), location: $0.location) },
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
