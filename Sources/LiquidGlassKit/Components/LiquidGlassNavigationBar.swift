// LiquidGlassNavigationBar.swift — iOS 26's navigation bar look for iOS 16–25: no bar background, a
// soft wash when content scrolls under, a glass back button and glass toolbar buttons.

import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// iOS 26's navigation bar for every navigation bar in the app, below iOS 26.
///
/// ```swift
/// // At launch (AppDelegate / App init), before the first bar shows:
/// LiquidGlassNavigationBar.applyAppearance()
/// ```
///
/// - With the content at the top: no bar background at all.
/// - With content scrolled under the bar: a wash of the background colour, strongest at the top of the
///   screen and fading to nothing at the bar's bottom edge, so the title stays readable without a hard
///   bar edge. (UIKit switches between the two by itself as you scroll.)
/// - The back button: a glass circle with a chevron, no title.
///
/// Toolbar buttons get their glass one by one with `.liquidGlassToolbarButton()` (SwiftUI draws them
/// itself, out of reach of UIKit's appearance). Does nothing on iOS 26 and later.
public enum LiquidGlassNavigationBar {
    /// Sets the look on `UINavigationBar.appearance()`; call once at launch.
    @MainActor
    public static func applyAppearance() {
        if #available(iOS 26.0, *) { return }
        let proxy = UINavigationBar.appearance()
        proxy.standardAppearance = appearance(scrolledUnder: true)
        proxy.compactAppearance = appearance(scrolledUnder: true)
        proxy.scrollEdgeAppearance = appearance(scrolledUnder: false)
        proxy.compactScrollEdgeAppearance = appearance(scrolledUnder: false)
        GlassBackButtonOverlay.install()
    }

    @MainActor
    static func appearance(scrolledUnder: Bool) -> UINavigationBarAppearance {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        if scrolledUnder {
            appearance.backgroundImage = GlassBarImages.scrollWash
            appearance.backgroundImageContentMode = .scaleToFill
        }
        // UIKit's back button stays (tap, long-press menu, swipe back) but draws nothing: the glass circle
        // is `GlassBackButtonOverlay`. (UIKit fits an indicator image into a fixed ~31 pt box away from
        // the edge, whatever its size or alignment rect, so the image can't be iOS 26's 44 pt circle.)
        let backImage = GlassBarImages.clearIndicator
        appearance.setBackIndicatorImage(backImage, transitionMaskImage: backImage)
        // The back title is drawn clear too.
        let backButton = UIBarButtonItemAppearance(style: .plain)
        for state in [backButton.normal, backButton.highlighted, backButton.disabled, backButton.focused] {
            state.titleTextAttributes = [.foregroundColor: UIColor.clear]
        }
        appearance.backButtonAppearance = backButton
        return appearance
    }
}

// MARK: - Toolbar buttons

public extension View {
    /// Glass for a toolbar button below iOS 26, like iOS 26's bar buttons: a circle for icons
    /// (`shape: .circle`), a capsule for text, `.prominent` for a confirming action. Nothing on iOS 26,
    /// where toolbar buttons are glass already.
    func liquidGlassToolbarButton(
        _ prominence: LiquidGlassButtonProminence = .regular,
        shape: LiquidGlassButtonShape = .capsule
    ) -> some View {
        modifier(LiquidGlassToolbarButtonModifier(prominence: prominence, shape: shape))
    }
}

private struct LiquidGlassToolbarButtonModifier: ViewModifier {
    let prominence: LiquidGlassButtonProminence
    let shape: LiquidGlassButtonShape

    @Environment(\.liquidGlassRendering) private var rendering

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            content
        } else {
            customStyle(content)
        }
        #else
        customStyle(content)
        #endif
    }

    /// iOS 26's bar buttons: 44 pt tall (a 44 pt circle for icons), icons and titles in the primary
    /// colour, not the tint, unless the button sets its own colour.
    private func customStyle(_ content: Content) -> some View {
        var style = LiquidGlassButtonStyle(prominence, shape: shape, tintsLabel: false,
                                           minimumHeight: GlassBarImages.backButtonSize)
        // The same circle as the back button, so the bar's buttons all match.
        style.usesBarLook = true
        return content
            .buttonStyle(style)
            .foregroundStyle(Color.primary)
    }
}

// MARK: - Images

/// The bar's images, each with a light and a dark version (`UIImageAsset`), drawn once.
@MainActor
enum GlassBarImages {
    /// iOS 26's back button: a 44 pt circle, 16 pt from the screen edge, centred in the 44 pt bar row.
    static let backButtonSize: CGFloat = 44
    static let backButtonLeading: CGFloat = 16

    /// An empty image the size of UIKit's own chevron, so the back button keeps its usual tap area.
    static let clearIndicator: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 13, height: 21))
        .image { _ in }
        .withRenderingMode(.alwaysOriginal)

    /// A static glass circle: white-ish fill, a bright rim and a faint outline, with the chevron.
    /// (A bar button's image can't sample what's behind it, so this glass has no blur.)
    static let backCircle: UIImage = dynamicImage { isDark in
        let size = CGSize(width: backButtonSize, height: backButtonSize)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 0.5, dy: 0.5)
            let circle = UIBezierPath(ovalIn: rect)
            BarButtonLook.fill(isDark: isDark).setFill()
            circle.fill()
            BarButtonLook.rim(isDark: isDark).setStroke()
            circle.lineWidth = 1
            circle.stroke()
            BarButtonLook.outline(isDark: isDark).setStroke()
            UIBezierPath(ovalIn: rect.insetBy(dx: -0.25, dy: -0.25)).stroke()
            _ = context
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    /// The chevron on the circle, in the same 44 pt square: its own image so it can dim while pressed.
    static let backChevron: UIImage = dynamicImage { isDark in
        let size = CGSize(width: backButtonSize, height: backButtonSize)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { _ in
            let config = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
            if let chevron = UIImage(systemName: "chevron.backward", withConfiguration: config)?
                .withTintColor(isDark ? .white : UIColor(white: 0.1, alpha: 1), renderingMode: .alwaysOriginal) {
                let origin = CGPoint(x: (size.width - chevron.size.width) / 2 - 1,
                                     y: (size.height - chevron.size.height) / 2)
                chevron.draw(at: origin)
            }
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    /// The background colour, strongest at the top of the screen, fading out at the bar's bottom edge.
    static let scrollWash: UIImage = dynamicImage { isDark in
        let size = CGSize(width: 1, height: 64)
        let base = isDark ? UIColor.black : UIColor.white
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let colors = [
                base.withAlphaComponent(0.94).cgColor,
                base.withAlphaComponent(0.82).cgColor,
                base.withAlphaComponent(0).cgColor
            ] as CFArray
            let locations: [CGFloat] = [0, 0.55, 1]
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations
            ) else { return }
            context.cgContext.drawLinearGradient(
                gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: []
            )
        }
    }

    private static func dynamicImage(_ draw: (_ isDark: Bool) -> UIImage) -> UIImage {
        let asset = UIImageAsset()
        let light = draw(false)
        let dark = draw(true)
        asset.register(light, with: UITraitCollection(userInterfaceStyle: .light))
        asset.register(dark, with: UITraitCollection(userInterfaceStyle: .dark))
        return asset.image(with: UITraitCollection.current)
    }
}

// MARK: - Back button circle

/// Draws iOS 26's glass back circle in every navigation bar that shows a back button (iOS 16–25), over
/// UIKit's back button, which draws nothing (see `appearance(scrolledUnder:)`) but still takes the taps.
/// Pressing it grows the circle and lights it up like the kit's other glass buttons.
@MainActor
enum GlassBackButtonOverlay {
    private static var isInstalled = false
    private static let viewTag = 0x4C47_4B42
    /// The row the back button sits in; with a large title the bar is taller and the circle stays in it.
    private static let rowHeight: CGFloat = 44
    /// How far outside the circle a finger can be and still count as on it, like a button's touch slop.
    private static let touchSlop: CGFloat = 12

    /// Hooks `UINavigationBar.layoutSubviews` once, so every bar (SwiftUI's included) places the circle.
    static func install() {
        guard !isInstalled else { return }
        isInstalled = true
        guard
            let original = class_getInstanceMethod(UINavigationBar.self, #selector(UINavigationBar.layoutSubviews)),
            let replacement = class_getInstanceMethod(
                UINavigationBar.self, #selector(UINavigationBar.liquidGlassLayoutSubviews)
            )
        else { return }
        method_exchangeImplementations(original, replacement)
    }

    static func update(_ bar: UINavigationBar) {
        let circle = circleView(in: bar)
        let size = GlassBarImages.backButtonSize
        let leading = GlassBarImages.backButtonLeading
        let isRightToLeft = bar.effectiveUserInterfaceLayoutDirection == .rightToLeft
        // bounds + center, not frame: the press scales the circle with its transform.
        circle.bounds = CGRect(x: 0, y: 0, width: size, height: size)
        circle.center = CGPoint(
            x: isRightToLeft ? bar.bounds.width - leading - size / 2 : leading + size / 2,
            y: rowHeight / 2
        )
        circle.isMirrored = isRightToLeft
        let alpha: CGFloat = showsBackButton(bar) ? 1 : 0
        if circle.alpha != alpha {
            if alpha == 0 { circle.setPressed(false, animated: false) }
            UIView.animate(withDuration: 0.2, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                circle.alpha = alpha
            }
        }
    }

    /// Whether a touch at `point` (in the bar) is on a visible circle.
    static func isOnCircle(_ point: CGPoint, in bar: UINavigationBar) -> Bool {
        guard let circle = bar.viewWithTag(viewTag) as? GlassBackCircleView, circle.alpha > 0.5 else { return false }
        let radius = GlassBarImages.backButtonSize / 2 + touchSlop
        return hypot(point.x - circle.center.x, point.y - circle.center.y) <= radius
    }

    private static func showsBackButton(_ bar: UINavigationBar) -> Bool {
        guard bar.backItem != nil, let item = bar.topItem, !item.hidesBackButton else { return false }
        if let leftItems = item.leftBarButtonItems, !leftItems.isEmpty, !item.leftItemsSupplementBackButton {
            return false
        }
        return true
    }

    private static func circleView(in bar: UINavigationBar) -> GlassBackCircleView {
        if let existing = bar.viewWithTag(viewTag) as? GlassBackCircleView { return existing }
        let view = GlassBackCircleView(size: GlassBarImages.backButtonSize)
        view.tag = viewTag
        view.alpha = 0
        // Above the bar's background, under its content (title, buttons).
        bar.insertSubview(view, at: min(1, bar.subviews.count))
        bar.addGestureRecognizer(BackCirclePressObserver(circle: view))
        return view
    }
}

/// The glass circle and its press look, as iOS 26's back button (measured from a recording): pressed,
/// it zooms to ~60 pt, brightens and greys its chevron; it leans and stretches toward the finger until
/// the finger lifts; then it shrinks past its size and wobbles back.
@MainActor
final class GlassBackCircleView: UIView {
    /// The chevron's opacity while pressed (iOS 26 greys it to about this).
    private static let pressedChevronAlpha: CGFloat = 0.78

    private let imageView = UIImageView(image: GlassBarImages.backCircle)
    private let chevronView = UIImageView(image: GlassBarImages.backChevron)
    private let glow = UIView()
    private let pressedScale: CGFloat
    private(set) var isPressed = false
    /// The rubber-band pull toward the finger while pressed.
    private var stretch: GlassStretch = .none

    var isMirrored = false {
        didSet { chevronView.transform = isMirrored ? CGAffineTransform(scaleX: -1, y: 1) : .identity }
    }

    init(size: CGFloat) {
        pressedScale = GlassAppearance.pressedScale(for: CGSize(width: size, height: size))
        super.init(frame: CGRect(x: 0, y: 0, width: size, height: size))
        isUserInteractionEnabled = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = Float(BarButtonLook.shadowOpacity)
        layer.shadowRadius = BarButtonLook.shadowRadius
        layer.shadowOffset = CGSize(width: 0, height: BarButtonLook.shadowY)
        layer.shadowPath = UIBezierPath(ovalIn: bounds).cgPath

        imageView.frame = bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(imageView)

        // Pressed glass brightens: iOS 26's goes fully white in light mode.
        glow.backgroundColor = UIColor { traits in
            BarButtonLook.pressGlow(isDark: traits.userInterfaceStyle == .dark)
        }
        glow.frame = bounds
        glow.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        glow.layer.cornerRadius = size / 2
        glow.alpha = 0
        glow.isUserInteractionEnabled = false
        addSubview(glow)

        chevronView.frame = bounds
        chevronView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(chevronView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func setPressed(_ pressed: Bool, animated: Bool = true) {
        guard pressed != isPressed else { return }
        isPressed = pressed
        if !pressed { stretch = .none }
        guard animated else { applyLook(); return }
        // Quick in; on release the zoom and the pull spring back together, with the wobble.
        let spring = pressed
            ? GlassMotion.pressSpring(length: bounds.width)
            : GlassMotion.releaseSpring(length: bounds.width)
        animate(response: spring.response, damping: spring.damping)
    }

    /// Follows the finger while pressed: `translation` is how far it moved since the press began.
    func setDrag(_ translation: CGSize) {
        guard isPressed else { return }
        stretch = GlassStretch.forDrag(translation, glassSize: bounds.size)
        let spring = GlassMotion.pressSpring(length: bounds.width)
        animate(response: spring.response, damping: spring.damping)
    }

    private func applyLook() {
        let scale = isPressed ? pressedScale : 1
        // The whole circle zooms and moves; only the glass (disc and glow) stretches, not the chevron.
        transform = CGAffineTransform(translationX: stretch.offset.width, y: stretch.offset.height)
            .scaledBy(x: scale, y: scale)
        let glassStretch = CGAffineTransform(scaleX: stretch.scaleX, y: stretch.scaleY)
        imageView.transform = glassStretch
        glow.transform = glassStretch
        glow.alpha = isPressed ? 1 : 0
        chevronView.alpha = isPressed ? Self.pressedChevronAlpha : 1
    }

    /// A spring given like SwiftUI's (response, damping fraction).
    private func animate(response: Double, damping: Double) {
        UIView.animate(
            withDuration: response,
            delay: 0,
            usingSpringWithDamping: CGFloat(damping),
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState, .allowUserInteraction],
            animations: applyLook
        )
    }
}

/// Watches touches on the bar to press the circle, without ever recognizing: UIKit's back button, its
/// long-press menu and swipe-back get every touch as before.
@MainActor
private final class BackCirclePressObserver: UIGestureRecognizer {
    private weak var circle: GlassBackCircleView?
    private var start: CGPoint?

    init(circle: GlassBackCircleView) {
        self.circle = circle
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard touches.count == 1, let bar = view as? UINavigationBar, let touch = touches.first,
              GlassBackButtonOverlay.isOnCircle(touch.location(in: bar), in: bar) else {
            release()
            return
        }
        // One glass at a time, shared with the glass buttons.
        guard let circle, GlassTouchTracker.shared.claim(ObjectIdentifier(circle)) else {
            release()
            return
        }
        start = touch.location(in: bar)
        circle.setPressed(true)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let bar = view as? UINavigationBar, let touch = touches.first, let start else { return }
        // Like the search button's glass, it stays with the finger until it lifts, even off the circle.
        let location = touch.location(in: bar)
        circle?.setDrag(CGSize(width: location.x - start.x, height: location.y - start.y))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { release() }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { release() }

    private func release() {
        start = nil
        if let circle { GlassTouchTracker.shared.relinquish(ObjectIdentifier(circle)) }
        circle?.setPressed(false)
        state = .failed
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    /// Never reset when UIKit's back button or another recognizer takes the touch.
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
}

extension UINavigationBar {
    /// Swapped with `layoutSubviews` by `GlassBackButtonOverlay.install()`: this call runs the original.
    @objc fileprivate func liquidGlassLayoutSubviews() {
        liquidGlassLayoutSubviews()
        GlassBackButtonOverlay.update(self)
        BarButtonUnclipper.unclip(self)
    }
}

// MARK: - Shared bar button look

/// The look of every bar button below iOS 26, the back circle and toolbar buttons alike: a near-white
/// (or dark grey) fill, a bright rim, a faint outline and a soft shadow; a white glow while pressed.
enum BarButtonLook {
    static let shadowOpacity: Double = 0.08
    static let shadowRadius: CGFloat = 8
    static let shadowY: CGFloat = 2

    static func fill(isDark: Bool) -> UIColor {
        UIColor(white: isDark ? 0.24 : 1, alpha: isDark ? 0.92 : 0.9)
    }

    static func rim(isDark: Bool) -> UIColor {
        UIColor(white: 1, alpha: isDark ? 0.28 : 0.95)
    }

    static func outline(isDark: Bool) -> UIColor {
        UIColor(white: 0, alpha: isDark ? 0 : 0.08)
    }

    /// Pressed glass brightens: iOS 26's goes fully white in light mode.
    static func pressGlow(isDark: Bool) -> UIColor {
        UIColor(white: 1, alpha: isDark ? 0.16 : 0.6)
    }
}

/// `BarButtonLook` in SwiftUI, for toolbar buttons (in any shape: a circle for icons, a capsule for text).
struct BarButtonGlass<S: Shape>: View {
    let shape: S
    let isDark: Bool
    let isPressed: Bool
    /// The glass's size and outline kind: known kinds get the cached shadow image (no live shadow pass).
    var size: CGSize = .zero
    var kind: GlassShapeKind = .other

    var body: some View {
        ZStack {
            shape.fill(Color(uiColor: BarButtonLook.fill(isDark: isDark)))
            // A 2 pt stroke clipped to the shape: a 1 pt rim just inside the edge.
            shape.stroke(Color(uiColor: BarButtonLook.rim(isDark: isDark)), lineWidth: 2)
        }
        // Clipped inside one bitmap, drawn once, instead of a mask.
        .clipShape(shape)
        .drawingGroup()
        .overlay(shape.fill(Color(uiColor: BarButtonLook.pressGlow(isDark: isDark))).opacity(isPressed ? 1 : 0))
        .overlay(shape.stroke(Color(uiColor: BarButtonLook.outline(isDark: isDark)), lineWidth: 0.5))
        .background { shadow }
    }

    @ViewBuilder
    private var shadow: some View {
        if kind.isKnown {
            GlassShadowImageView(kind: kind, size: size, opacity: BarButtonLook.shadowOpacity,
                                 radius: BarButtonLook.shadowRadius / 2, offsetY: BarButtonLook.shadowY)
        } else {
            shape.fill(Color.black)
                .shadow(color: .black.opacity(BarButtonLook.shadowOpacity),
                        radius: BarButtonLook.shadowRadius / 2, x: 0, y: BarButtonLook.shadowY)
        }
    }
}

// MARK: - Unclipped bar buttons

/// A pressed toolbar button zooms past its 44 pt row (`GlassAppearance.pressedScale`, up to ~60 pt),
/// and below iOS 26 the row clips it flat at the top and bottom. This lets the bar's button stacks and
/// the row they sit in draw outside their bounds. Hit-testing is unchanged.
@MainActor
enum BarButtonUnclipper {
    static func unclip(_ bar: UINavigationBar) {
        for contentView in bar.subviews where name(of: contentView).contains("NavigationBarContentView") {
            if contentView.clipsToBounds { contentView.clipsToBounds = false }
            for stack in contentView.subviews where name(of: stack).contains("ButtonBarStackView") {
                unclip(stack, depth: 4)
            }
        }
    }

    /// The stack and a few levels of the views inside it (UIKit wrappers around the SwiftUI button).
    private static func unclip(_ view: UIView, depth: Int) {
        if view.clipsToBounds { view.clipsToBounds = false }
        guard depth > 0 else { return }
        for child in view.subviews { unclip(child, depth: depth - 1) }
    }

    private static func name(of view: UIView) -> String {
        String(describing: type(of: view))
    }
}
