// LiquidGlassButtonStyle.swift — iOS 26's `.glass` / `.glassProminent` button styles for iOS 16+.

import Combine
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// Regular glass, or glass filled with the tint colour, like iOS 26's `.glassProminent`.
public enum LiquidGlassButtonProminence: Equatable, Sendable {
    /// Clear frosted glass; the label is drawn in the tint colour.
    case regular
    /// Glass filled with the environment's `.tint(…)`; the label is white.
    case prominent
}

/// The glass button's outline.
public enum LiquidGlassButtonShape: Equatable, Sendable {
    /// On iOS 26 the system's choice (and any `.buttonBorderShape(…)` you set); a capsule below it.
    case automatic
    case capsule
    /// A circle at least as wide as the button is tall: for icon-only buttons.
    case circle
    case roundedRectangle(cornerRadius: CGFloat)

    var isCircle: Bool { self == .circle }

    var shape: AnyShape {
        switch self {
        case .automatic, .capsule:
            return AnyShape(Capsule())
        case .circle:
            return AnyShape(Circle())
        case .roundedRectangle(let cornerRadius):
            return AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

/// Sizes per `controlSize`, close to iOS 26's glass buttons.
public struct LiquidGlassButtonLayout: Equatable {
    /// The button's height for a one-line label; a circle's width too.
    public var minHeight: CGFloat
    public var horizontalPadding: CGFloat
    /// Only matters for labels taller than `minHeight` (several lines, large text).
    public var verticalPadding: CGFloat

    public init(controlSize: ControlSize) {
        switch controlSize {
        case .mini:
            self.init(minHeight: 24, horizontalPadding: 10, verticalPadding: 3)
        case .small:
            self.init(minHeight: 30, horizontalPadding: 12, verticalPadding: 4)
        case .regular:
            self.init(minHeight: 36, horizontalPadding: 16, verticalPadding: 6)
        case .large:
            self.init(minHeight: 48, horizontalPadding: 20, verticalPadding: 8)
        default:
            // .extraLarge (iOS 17+).
            self.init(minHeight: 56, horizontalPadding: 24, verticalPadding: 10)
        }
    }

    init(minHeight: CGFloat, horizontalPadding: CGFloat, verticalPadding: CGFloat) {
        self.minHeight = minHeight
        self.horizontalPadding = horizontalPadding
        self.verticalPadding = verticalPadding
    }
}

/// The custom glass button, on every iOS version. Usually you want `.liquidGlassButtonStyle(…)`
/// instead, which uses the system glass buttons on iOS 26 and this style below it.
///
/// Pressing grows the glass a little and lights it up. The press comes from the button itself, so the
/// button scrolls normally inside a `ScrollView`.
public struct LiquidGlassButtonStyle: ButtonStyle {
    public var prominence: LiquidGlassButtonProminence
    public var shape: LiquidGlassButtonShape
    /// Draws a regular button's label in the tint colour. `false` leaves the label's colour to the caller,
    /// for wrappers that set the tint *outside* the button, so a `.foregroundColor(…)` on the button wins
    /// as it does on iOS 26.
    public var tintsLabel: Bool
    /// Overrides the control size's height (and a circle's width), e.g. 44 pt for bar buttons.
    public var minimumHeight: CGFloat?
    /// Bar buttons: drawn like the back circle (see `BarButtonGlass`).
    var usesBarLook = false

    public init(
        _ prominence: LiquidGlassButtonProminence = .regular,
        shape: LiquidGlassButtonShape = .automatic,
        tintsLabel: Bool = true,
        minimumHeight: CGFloat? = nil
    ) {
        self.prominence = prominence
        self.shape = shape
        self.tintsLabel = tintsLabel
        self.minimumHeight = minimumHeight
    }

    public func makeBody(configuration: Configuration) -> some View {
        LiquidGlassButtonBody(configuration: configuration, prominence: prominence, shape: shape,
                              tintsLabel: tintsLabel, minimumHeight: minimumHeight, usesBarLook: usesBarLook)
    }
}

public extension ButtonStyle where Self == LiquidGlassButtonStyle {
    /// Custom regular glass on every iOS version (see `LiquidGlassButtonStyle`).
    static var liquidGlass: LiquidGlassButtonStyle { LiquidGlassButtonStyle(.regular) }
    /// Custom prominent glass on every iOS version (see `LiquidGlassButtonStyle`).
    static var liquidGlassProminent: LiquidGlassButtonStyle { LiquidGlassButtonStyle(.prominent) }
}

private struct LiquidGlassButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let prominence: LiquidGlassButtonProminence
    let shape: LiquidGlassButtonShape
    let tintsLabel: Bool
    let minimumHeight: CGFloat?
    let usesBarLook: Bool

    @Environment(\.controlSize) private var controlSize
    @Environment(\.isEnabled) private var isEnabled

    private var layout: LiquidGlassButtonLayout {
        var layout = LiquidGlassButtonLayout(controlSize: controlSize)
        if let minimumHeight { layout.minHeight = minimumHeight }
        return layout
    }

    var body: some View {
        configuration.label
            .multilineTextAlignment(.center)
            .padding(.horizontal, shape.isCircle ? layout.verticalPadding : layout.horizontalPadding)
            .padding(.vertical, layout.verticalPadding)
            .frame(minWidth: shape.isCircle ? layout.minHeight : nil, minHeight: layout.minHeight)
            .modifier(LabelForeground(style: foreground))
            .modifier(GlassButtonInteraction(glass: glass, shape: shape.shape, isPressed: configuration.isPressed))
    }

    private var glass: LiquidGlass {
        var glass = LiquidGlass.regular.interactive(isEnabled).resolvedForButton
        glass.usesBarLook = usesBarLook && prominence == .regular
        if prominence == .prominent {
            if isEnabled {
                glass.usesEnvironmentTint = true
            } else {
                glass.tintColor = Color(uiColor: .systemGray3)
            }
        }
        return glass
    }

    /// `nil`: the label keeps the colour around it.
    private var foreground: AnyShapeStyle? {
        switch (prominence, isEnabled) {
        case (.prominent, true):
            return AnyShapeStyle(Color.white)
        case (.prominent, false):
            return AnyShapeStyle(Color.white.opacity(0.7))
        case (.regular, true):
            return tintsLabel ? AnyShapeStyle(.tint) : nil
        case (.regular, false):
            return AnyShapeStyle(.tertiary)
        }
    }
}

private struct LabelForeground: ViewModifier {
    let style: AnyShapeStyle?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let style {
            content.foregroundStyle(style)
        } else {
            content
        }
    }
}

extension View {
    /// The custom glass button the way iOS 26's `.glass` colours it: the label is the tint colour unless
    /// the button (or its label) sets its own foreground colour.
    func liquidGlassCustomButtonStyle(
        _ prominence: LiquidGlassButtonProminence,
        shape: LiquidGlassButtonShape
    ) -> some View {
        // The tint goes outside the button, so a colour set on the button itself is nearer the label and wins.
        buttonStyle(LiquidGlassButtonStyle(prominence, shape: shape, tintsLabel: false))
            .foregroundStyle(.tint)
    }
}

// MARK: - Any glass behind a button

/// Puts `glass` behind a button's label, in `shape`, with no padding or sizing of its own: for buttons
/// that lay out their own label (a design system's button).
///
/// iOS 26+: the system `glassEffect` (pass `.interactive()` glass for the system press). Below it
/// (or under `.liquidGlassRendering(.custom)`): the custom glass, pressed by the button itself so it
/// doesn't get in the way of scrolling.
public struct LiquidGlassEffectButtonStyle<S: Shape>: ButtonStyle {
    public var glass: LiquidGlass
    public var shape: S

    public init(_ glass: LiquidGlass, in shape: S) {
        self.glass = glass
        self.shape = shape
    }

    public func makeBody(configuration: Configuration) -> some View {
        LiquidGlassEffectButtonBody(configuration: configuration, glass: glass, shape: shape)
    }
}

private struct LiquidGlassEffectButtonBody<S: Shape>: View {
    let configuration: ButtonStyleConfiguration
    let glass: LiquidGlass
    let shape: S

    @Environment(\.liquidGlassRendering) private var rendering

    @ViewBuilder
    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            // Interactive system glass handles the press (grow, light, stretch) itself.
            configuration.label
                .contentShape(shape)
                .glassEffect(glass.nativeGlass, in: shape)
        } else {
            customGlass
        }
        #else
        customGlass
        #endif
    }

    private var customGlass: some View {
        configuration.label
            .modifier(GlassButtonInteraction(glass: glass.resolvedForButton, shape: shape,
                                             isPressed: configuration.isPressed))
    }
}

public extension ButtonStyle {
    /// `glass` behind the label, in `shape` (see `LiquidGlassEffectButtonStyle`).
    static func liquidGlassEffect<S: Shape>(_ glass: LiquidGlass, in shape: S) -> Self
    where Self == LiquidGlassEffectButtonStyle<S> {
        LiquidGlassEffectButtonStyle(glass, in: shape)
    }
}

// MARK: - System on iOS 26, custom below

public extension View {
    /// Glass buttons: iOS 26's `.glass` / `.glassProminent` on iOS 26 and later, `LiquidGlassButtonStyle`
    /// below it (or everywhere under `.liquidGlassRendering(.custom)`).
    ///
    /// The prominent fill is the environment's tint, so `.tint(…)` works before or after this call.
    func liquidGlassButtonStyle(
        _ prominence: LiquidGlassButtonProminence = .regular,
        shape: LiquidGlassButtonShape = .automatic
    ) -> some View {
        modifier(LiquidGlassButtonStyleModifier(prominence: prominence, shape: shape))
    }
}

private struct LiquidGlassButtonStyleModifier: ViewModifier {
    let prominence: LiquidGlassButtonProminence
    let shape: LiquidGlassButtonShape

    @Environment(\.liquidGlassRendering) private var rendering

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            systemStyle(content)
        } else {
            content.liquidGlassCustomButtonStyle(prominence, shape: shape)
        }
        #else
        content.liquidGlassCustomButtonStyle(prominence, shape: shape)
        #endif
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    @ViewBuilder
    private func systemStyle(_ content: Content) -> some View {
        switch prominence {
        case .regular:
            withBorderShape(content).buttonStyle(.glass)
        case .prominent:
            withBorderShape(content).buttonStyle(.glassProminent)
        }
    }

    @available(iOS 26.0, *)
    @ViewBuilder
    private func withBorderShape(_ content: Content) -> some View {
        switch shape {
        case .automatic:
            content
        case .capsule:
            content.buttonBorderShape(.capsule)
        case .circle:
            content.buttonBorderShape(.circle)
        case .roundedRectangle(let cornerRadius):
            content.buttonBorderShape(.roundedRectangle(radius: cornerRadius))
        }
    }
    #endif
}

// MARK: - Press, drag and light

/// A glass button's press, moving like the tab bar's search button (touch-driven glass): it grows
/// when pressed, the light follows the finger, the glass leans and stretches toward it, and it stays
/// with the finger until it lifts (even off the button), then springs back with a wobble.
///
/// The button's own `isPressed` starts it; the finger comes from `GlassTouchTracker`, which watches
/// the window's touches without taking any, so the button still scrolls inside a `ScrollView` and its
/// action fires as usual. A scroll that takes over the touch ends it.
struct GlassButtonInteraction<S: Shape>: ViewModifier {
    let glass: LiquidGlass
    let shape: S
    let isPressed: Bool

    @State private var isEngaged = false
    /// This button's claim on the one-at-a-time press (see `GlassTouchTracker.claim`).
    @State private var pressID = UUID()
    @State private var drag: CGSize = .zero
    @State private var touchPoint: UnitPoint = .center

    /// The springs are the same for every size (`GlassMotion`), so the button's size isn't measured.
    private var length: CGFloat { 0 }

    func body(content: Content) -> some View {
        content
            // iOS 26 fades the label while the glass is pressed; the glass itself stays bright.
            .opacity(isEngaged ? GlassMotion.pressedLabelOpacity : 1)
            .modifier(GlassEffectModifier(
                glass: glass,
                shape: shape,
                // Only while a finger is down: SwiftUI can leave `isPressed` on after a tap that presents
                // another screen, which kept the glass zoomed.
                buttonPress: isEngaged,
                buttonDrag: drag,
                buttonTouchPoint: touchPoint
            ))
            .background {
                if isEngaged {
                    GlassTouchFollower(
                        onMove: { translation, point in
                            // A follower being removed still hears the finger for a moment; the next
                            // press elsewhere then stretched this button and nothing reset it.
                            guard isEngaged else { return }
                            var noAnimation = Transaction()
                            noAnimation.disablesAnimations = true
                            withTransaction(noAnimation) { touchPoint = point }
                            withTransaction(Self.animated(GlassMotion.pressIn(length: length))) { drag = translation }
                        },
                        onLift: release
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    // Gone at once when the press ends, never kept alive by a removal animation.
                    .transition(.identity)
                }
            }
            .onAppear { GlassTouchTracker.shared.installIfNeeded() }
            .onChange(of: isPressed) { pressed in
                guard pressed, !isEngaged else { return }
                // Changed inside SwiftUI's own press update the zoom jumped in one frame (even with a
                // fresh animated transaction); one main-loop turn later it animates at the tab bar's
                // pace, like the release (which starts outside the button's update too).
                DispatchQueue.main.async {
                    guard !isEngaged, GlassTouchTracker.shared.location != nil,
                          GlassTouchTracker.shared.claim(pressID) else { return }
                    // Each press starts from rest, whatever an earlier one left behind.
                    drag = .zero
                    touchPoint = .center
                    withTransaction(Self.animated(GlassMotion.pressIn(length: length))) { isEngaged = true }
                }
            }
            // Leaving the screen (or a presented screen covering it) ends any press.
            .onDisappear {
                GlassTouchTracker.shared.relinquish(pressID)
                isEngaged = false
                drag = .zero
            }
    }

    /// A transaction that animates even inside one where SwiftUI turned animations off.
    private static func animated(_ animation: Animation) -> Transaction {
        var transaction = Transaction(animation: animation)
        transaction.disablesAnimations = false
        return transaction
    }

    private func release() {
        GlassTouchTracker.shared.relinquish(pressID)
        guard isEngaged else { return }
        withTransaction(Self.animated(GlassMotion.release(length: length))) {
            isEngaged = false
            drag = .zero
        }
    }
}

/// Follows the tracked finger from when this view appears (the press began): how far it moved, and
/// where it is over this view (for the light). Calls `onLift` when the finger lifts or a scroll takes it.
private struct GlassTouchFollower: View {
    let onMove: (_ translation: CGSize, _ point: UnitPoint) -> Void
    let onLift: () -> Void

    @State private var start: CGPoint?

    var body: some View {
        GeometryReader { proxy in
            Color.clear
                .onReceive(GlassTouchTracker.shared.$location) { location in
                    guard let location else {
                        onLift()
                        return
                    }
                    let frame = proxy.frame(in: .global)
                    let point = UnitPoint(
                        x: frame.width > 0 ? (location.x - frame.minX) / frame.width : 0.5,
                        y: frame.height > 0 ? (location.y - frame.minY) / frame.height : 0.5
                    )
                    guard let start else {
                        start = location
                        onMove(.zero, point)
                        return
                    }
                    onMove(CGSize(width: location.x - start.x, height: location.y - start.y), point)
                }
        }
    }
}

/// Where the first finger on screen is, in window coordinates; `nil` with no finger down. Fed by a
/// gesture recognizer on each window that never recognizes, so it takes no touches from anything.
@MainActor
final class GlassTouchTracker: ObservableObject {
    static let shared = GlassTouchTracker()

    @Published fileprivate(set) var location: CGPoint?

    /// The glass being pressed. Like iOS 26's liquid glass, only one piece reacts at a time: a second
    /// one doesn't press or stretch while another is held.
    private var pressOwner: AnyHashable?

    /// Takes the press for `owner`; `false` if another glass holds it.
    func claim(_ owner: AnyHashable) -> Bool {
        if let pressOwner, pressOwner != owner { return false }
        pressOwner = owner
        return true
    }

    fileprivate func releaseAllPresses() { pressOwner = nil }

    /// Gives the press back, if `owner` holds it.
    func relinquish(_ owner: AnyHashable) {
        if pressOwner == owner { pressOwner = nil }
    }

    /// Windows that already have a watcher (weak: a closed window drops out).
    private let watchedWindows = NSHashTable<UIWindow>.weakObjects()
    private var isObservingWindows = false

    /// Adds the watcher to every window that doesn't have one yet. Every glass button calls this when it
    /// appears, so after the first call it returns at once: new windows (sheets on iPad, overlays) are
    /// picked up as they become visible.
    func installIfNeeded() {
        guard !isObservingWindows else { return }
        isObservingWindows = true
        NotificationCenter.default.addObserver(
            forName: UIWindow.didBecomeVisibleNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let window = note.object as? UIWindow else { return }
            MainActor.assumeIsolated { self?.watch(window) }
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows { watch(window) }
        }
    }

    /// Adds the watcher to `window`, once.
    private func watch(_ window: UIWindow) {
        guard !watchedWindows.contains(window) else { return }
        watchedWindows.add(window)
        window.addGestureRecognizer(TouchWatchingRecognizer(tracker: self))
    }
}

@MainActor
private final class TouchWatchingRecognizer: UIGestureRecognizer {
    private weak var tracker: GlassTouchTracker?
    private weak var trackedTouch: UITouch?

    init(tracker: GlassTouchTracker) {
        self.tracker = tracker
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard trackedTouch == nil, let touch = touches.first else { return }
        trackedTouch = touch
        tracker?.location = touch.location(in: nil)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        tracker?.location = touch.location(in: nil)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        finish(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        finish(touches)
    }

    override func reset() {
        super.reset()
        trackedTouch = nil
        tracker?.location = nil
        // No finger, no press: never leave the press held, whatever didn't hand it back.
        tracker?.releaseAllPresses()
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    /// Never reset by another recognizer taking the touch (a bar button's own, a button's tap): that
    /// lost the finger at once and the glass never stretched. It only watches, so it blocks nothing.
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    private func finish(_ touches: Set<UITouch>) {
        guard let touch = trackedTouch, touches.contains(touch) else { return }
        trackedTouch = nil
        tracker?.location = nil
        // Never recognized; failing ends this touch sequence and resets for the next.
        state = .failed
    }
}
