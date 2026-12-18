// LiquidGlassMenu.swift — iOS 26's glass menu (its button's glass grows into the menu) and glass context menu, for iOS 16+.

import SwiftUI
import UIKit

/// A menu whose button's glass grows into a glass panel of its buttons, like iOS 26's `Menu`.
///
/// ```swift
/// LiquidGlassMenu {
///     Button { edit() } label: { Label("Edit", systemImage: "pencil") }
///     Button { share() } label: { Label("Share", systemImage: "square.and.arrow.up") }
///     Divider()
///     Button(role: .destructive) { delete() } label: { Label("Delete", systemImage: "trash") }
/// } label: {
///     Image(systemName: "ellipsis")
/// }
/// .liquidGlassButtonStyle(shape: .circle)
/// ```
///
/// iOS 26+: the system `Menu`. Below it (or under `.liquidGlassRendering(.custom)`): tapping the label
/// hides it and its glass grows into the panel, in an overlay on top of the window (so nothing clips it);
/// tapping a row runs its action and the glass shrinks back into the label; tapping outside closes it.
///
/// The menu holds buttons (`Label` titles show their icon in a leading column), `Divider`s and `Text`.
/// Pickers, toggles and submenus aren't supported below iOS 26.
public struct LiquidGlassMenu<Content: View, MenuLabel: View>: View {
    private let content: Content
    private let label: MenuLabel

    @Environment(\.liquidGlassRendering) private var rendering
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.font) private var font

    @State private var isPresented = false
    /// The label's scale as the glass lands back in it (see `LiquidGlassMenuMotion.landingScale`).
    @State private var landingScale: CGFloat = 1

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> MenuLabel) {
        self.content = content()
        self.label = label()
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            Menu { content } label: { label }
        } else {
            customMenu
        }
        #else
        customMenu
        #endif
    }

    private var customMenu: some View {
        Button {
            isPresented = true
        } label: {
            label
        }
        // The label's glass becomes the panel's while the menu is open.
        .opacity(isPresented ? 0 : 1)
        .scaleEffect(landingScale)
        .background(
            LiquidGlassMenuPresenter(
                isPresented: isPresented,
                content: overlayContent,
                onClosed: land
            )
        )
        .accessibilityAddTraits(isPresented ? [.isSelected] : [])
    }

    /// The glass has shrunk back into the label, a little smaller than it: the label takes over at that
    /// size and swells back to its own, the drop landing that iOS 26's menu ends with.
    private func land() {
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            landingScale = LiquidGlassMenuMotion.landingScale
            isPresented = false
        }
        DispatchQueue.main.async {
            withAnimation(LiquidGlassMenuMotion.landingAnimation) { landingScale = 1 }
        }
    }

    /// The rows as the overlay shows them, with this place's environment (the overlay is its own view tree).
    private var overlayContent: some View {
        content
            .buttonStyle(LiquidGlassMenuRowStyle())
            .environment(\.colorScheme, colorScheme)
            .environment(\.layoutDirection, layoutDirection)
            .environment(\.locale, locale)
            .environment(\.dynamicTypeSize, dynamicTypeSize)
            .environment(\.font, font)
            .environment(\.liquidGlassRendering, rendering)
    }
}

// MARK: - Presenter

/// Sits behind the menu's label: knows its window and frame, and adds or updates the overlay there.
private struct LiquidGlassMenuPresenter<Content: View>: UIViewRepresentable {
    let isPresented: Bool
    let content: Content
    let onClosed: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.update(
            anchor: uiView,
            isPresented: isPresented,
            content: content,
            colorScheme: colorScheme,
            onClosed: onClosed
        )
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.remove()
    }

    @MainActor
    final class Coordinator {
        private var host: UIHostingController<LiquidGlassMenuOverlay<Content>>?
        private var labelFrame: CGRect = .zero
        private var isWaitingForWindow = false

        func update(
            anchor: UIView, isPresented: Bool, content: Content, colorScheme: ColorScheme,
            onClosed: @escaping () -> Void
        ) {
            guard isPresented else {
                isWaitingForWindow = false
                remove()
                return
            }
            guard let window = anchor.window else {
                waitForWindow(anchor: anchor, content: content, colorScheme: colorScheme, onClosed: onClosed)
                return
            }
            if host == nil {
                // Where the label is now; the menu keeps it while open.
                labelFrame = anchor.convert(anchor.bounds, to: nil)
            }
            let overlay = LiquidGlassMenuOverlay(
                labelFrame: labelFrame,
                safeInsets: window.safeAreaInsets,
                content: content,
                onClosed: onClosed
            )
            if let host {
                // Same root type, so the overlay keeps its state; the rows show the latest content.
                host.rootView = overlay
            } else {
                let host = UIHostingController(rootView: overlay)
                host.view.backgroundColor = .clear
                host.view.frame = window.bounds
                host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                host.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light
                window.addSubview(host.view)
                self.host = host
            }
        }

        func remove() {
            host?.view.removeFromSuperview()
            host = nil
        }

        /// Opened before the label is in a window (e.g. a toolbar item still being set up): try once more on
        /// the next turn; if there's still no window, close it again, so the label (hidden while open)
        /// comes back instead of staying hidden with no menu.
        private func waitForWindow(
            anchor: UIView, content: Content, colorScheme: ColorScheme, onClosed: @escaping () -> Void
        ) {
            guard !isWaitingForWindow else { return }
            isWaitingForWindow = true
            DispatchQueue.main.async { [weak self, weak anchor] in
                guard let self, self.isWaitingForWindow else { return }
                self.isWaitingForWindow = false
                guard let anchor, anchor.window != nil else {
                    onClosed()
                    return
                }
                self.update(
                    anchor: anchor, isPresented: true, content: content, colorScheme: colorScheme, onClosed: onClosed
                )
            }
        }
    }
}

// MARK: - Overlay

/// The open menu: a clear layer that closes it when tapped, the glass growing from the label into the
/// panel, and the rows.
struct LiquidGlassMenuOverlay<Content: View>: View {
    let labelFrame: CGRect
    let safeInsets: UIEdgeInsets
    let content: Content
    let onClosed: () -> Void

    /// The panel's size once laid out; the glass grows toward it.
    @State private var panelSize: CGSize?
    @State private var isOpen = false
    @State private var isClosing = false

    static var cornerRadius: CGFloat { 24 }
    private static var openAnimation: Animation { LiquidGlassMenuMotion.openAnimation }
    private static var closeAnimation: Animation { LiquidGlassMenuMotion.closeAnimation }
    static var closeDuration: TimeInterval { LiquidGlassMenuMotion.closeDuration }
    /// The rows fade on their own, quicker curve: out before the glass has shrunk much (so they never
    /// show outside it), in as it reaches full size.
    private static var rowsFadeIn: Animation { .easeOut(duration: 0.15).delay(0.03) }
    private static var rowsFadeOut: Animation { .easeOut(duration: 0.1) }
    /// The rows' scale while closed: they shrink into the button with the glass, not to 60 %, where
    /// they were left floating outside the shrinking glass.
    private static var closedRowsScale: CGFloat { 0.15 }

    var body: some View {
        GeometryReader { proxy in
            let layout = LiquidGlassMenuLayout(
                labelFrame: labelFrame,
                bounds: CGRect(origin: .zero, size: proxy.size),
                safeInsets: safeInsets
            )
            ZStack(alignment: .topLeading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { close() }
                    .accessibilityHidden(true)
                morphingGlass(layout)
                panel(layout)
            }
        }
        .ignoresSafeArea()
        .environment(\.liquidGlassMenuDismiss, LiquidGlassMenuDismissAction(action: close))
        .onPreferenceChange(LiquidGlassMenuPanelSizeKey.self) { size in
            guard let size, size.width > 0, size.height > 0 else { return }
            panelSize = size
            if !isOpen, !isClosing {
                withAnimation(Self.openAnimation) { isOpen = true }
            }
        }
    }

    /// Where the panel sits once open: at the top of its band opening downward, the bottom opening upward.
    private func panelFrame(_ layout: LiquidGlassMenuLayout) -> CGRect? {
        guard let panelSize else { return nil }
        let region = layout.region
        let height = min(panelSize.height, region.height)
        let originY = layout.opensDownward ? region.minY : region.maxY - height
        return CGRect(x: region.minX, y: originY, width: region.width, height: height)
    }

    /// One piece of glass, from the label's frame and roundness to the panel's.
    private func morphingGlass(_ layout: LiquidGlassMenuLayout) -> some View {
        let target = panelFrame(layout) ?? labelFrame
        // Closing, it shrinks a little past the label, which then swells back (`land()`).
        let closedFrame = isClosing ? Self.landingFrame(labelFrame) : labelFrame
        let frame = isOpen ? target : closedFrame
        let radius = isOpen ? Self.cornerRadius : min(closedFrame.width, closedFrame.height) / 2
        return Color.clear
            .frame(width: frame.width, height: frame.height)
            .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .offset(x: frame.minX, y: frame.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private static func landingFrame(_ labelFrame: CGRect) -> CGRect {
        let scale = LiquidGlassMenuMotion.landingScale
        let width = labelFrame.width * scale
        let height = labelFrame.height * scale
        return CGRect(x: labelFrame.midX - width / 2, y: labelFrame.midY - height / 2, width: width, height: height)
    }

    private func panel(_ layout: LiquidGlassMenuLayout) -> some View {
        let rows = VStack(alignment: .leading, spacing: 0) { content }
            .padding(.vertical, 8)
        return ViewThatFits(in: .vertical) {
            rows
            ScrollView { rows }
        }
        .frame(width: layout.region.width)
        .background(
            // Its size only: unaffected by the open/close scale below.
            GeometryReader { proxy in
                Color.clear.preference(key: LiquidGlassMenuPanelSizeKey.self, value: proxy.size)
            }
        )
        .opacity(isOpen ? 1 : 0)
        .animation(isOpen ? Self.rowsFadeIn : Self.rowsFadeOut, value: isOpen)
        .scaleEffect(isOpen ? 1 : Self.closedRowsScale, anchor: layout.growAnchor(for: labelFrame))
        .frame(
            width: layout.region.width,
            height: layout.region.height,
            alignment: layout.opensDownward ? .top : .bottom
        )
        .offset(x: layout.region.minX, y: layout.region.minY)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
    }

    private func close() {
        guard !isClosing else { return }
        isClosing = true
        withAnimation(Self.closeAnimation) { isOpen = false }
        // Once the glass is back in the label (iOS 16 has no animation completion). A fixed-length curve,
        // so this is exact: the old spring was still mid-shrink here and the glass jumped into the button.
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.closeDuration + 0.02) { onClosed() }
    }
}

/// The panel's laid-out size.
private struct LiquidGlassMenuPanelSizeKey: PreferenceKey {
    static let defaultValue: CGSize? = nil

    static func reduce(value: inout CGSize?, nextValue: () -> CGSize?) {
        value = nextValue() ?? value
    }
}

// MARK: - Motion

/// The menu's motion, measured against iOS 26's own menu (per-frame recordings, iPhone 17 Pro simulator).
public enum LiquidGlassMenuMotion {
    /// Opening: full size ~0.08 s after it starts, one overshoot of ~3 %, settled by ~0.35 s.
    public static var openAnimation: Animation { .spring(response: 0.25, dampingFraction: 0.72) }
    /// Closing: back into the button in ~0.2 s, evenly...
    public static var closeAnimation: Animation { .timingCurve(0.45, 0, 0.55, 1, duration: closeDuration) }
    public static var closeDuration: TimeInterval { 0.22 }
    /// ...landing at ~89 % of the button's size (measured 29 pt for a 32 pt button)...
    public static let landingScale: CGFloat = 0.88
    /// ...which then swells back to full size in ~0.12 s without overshooting.
    public static var landingAnimation: Animation { .spring(response: 0.24, dampingFraction: 0.9) }
}

// MARK: - ━━ Context menu ━━
// (Kept in this file so no project regeneration is needed; move to LiquidGlassContextMenu.swift at the
// next `tuist generate`.) iOS 26's glass context menu (long press) for iOS 16+.

// MARK: - API

/// A long-press menu, shaped like SwiftUI's `.contextMenu(menuItems:)` / `.contextMenu(menuItems:preview:)`.
///
/// ```swift
/// row.liquidGlassContextMenu {
///     Button { pin() } label: { Label("Pin", systemImage: "pin") }
///     Divider()
///     Button(role: .destructive) { delete() } label: { Label("Delete", systemImage: "trash") }
/// }
/// ```
///
/// iOS 26+: the system context menu. Below it (or under `.liquidGlassRendering(.custom)`): a long press
/// (with a haptic) lifts the view out of the screen, which blurs and dims behind it, and a glass panel of
/// the menu's rows grows next to it; tapping a row runs it, tapping anywhere else closes the menu and the
/// view settles back. The long press cancels the view's own tap, so a button underneath doesn't fire.
///
/// The menu holds what `LiquidGlassMenu` holds: buttons (`Label` icons in a leading column), `Divider`s
/// (use them between groups instead of `Section`) and `Text`. The lifted view is a picture of it taken at
/// the long press; a `preview` is drawn instead, with the place's colour scheme, text size and layout
/// direction (other environment values, an app's own included, don't reach it).
public extension View {
    func liquidGlassContextMenu<MenuItems: View>(@ViewBuilder menuItems: () -> MenuItems) -> some View {
        LiquidGlassContextMenuHost<Self, MenuItems, EmptyView>(content: self, menuItems: menuItems(), preview: nil)
    }

    func liquidGlassContextMenu<MenuItems: View, Preview: View>(
        @ViewBuilder menuItems: () -> MenuItems,
        @ViewBuilder preview: () -> Preview
    ) -> some View {
        LiquidGlassContextMenuHost(content: self, menuItems: menuItems(), preview: preview())
    }
}

// MARK: - Motion and layout

/// The context menu's motion. Tuned against iOS 26's (per-frame recordings, iPhone 17 Pro simulator).
public enum LiquidGlassContextMenuMotion {
    /// The press is noticed this early (the view starts to grow)...
    public static let pressBeginDelay: TimeInterval = 0.12
    /// ...and the menu opens once the finger has rested this long, without moving more than 10 pt.
    public static let pressDuration: TimeInterval = 0.5
    /// While the finger rests the view grows toward this (iOS 26: ~4 %, easing over ~0.5 s)...
    public static let pressScale: CGFloat = 1.04
    public static var pressAnimation: Animation { .easeOut(duration: 0.45) }
    public static var pressReleaseAnimation: Animation { .spring(response: 0.3, dampingFraction: 0.8) }
    /// ...and once open it settles a little smaller, lifted above the blurred screen.
    public static let liftScale: CGFloat = 1.02
    /// The view lifting into place and the panel growing out of it.
    public static var openAnimation: Animation { .spring(response: 0.3, dampingFraction: 0.8) }
    public static var menuOpenAnimation: Animation { LiquidGlassMenuMotion.openAnimation }
    /// iOS 26 blurs the screen quickly (~0.12 s) and lightly.
    public static var backdropInAnimation: Animation { .easeOut(duration: 0.14) }
    /// Closing: the panel goes first and the view settles back into its place.
    public static var closeAnimation: Animation { .spring(response: 0.3, dampingFraction: 0.92) }
    public static var menuCloseAnimation: Animation { .easeOut(duration: 0.14) }
    public static var backdropOutAnimation: Animation { .easeOut(duration: 0.22) }
    /// When the overlay is removed after closing (the view is back in place by then).
    public static let closeDuration: TimeInterval = 0.3
    /// How much of the system's thinnest material blurs the screen behind (measured: iOS 26's is far
    /// lighter than the full material).
    public static let backdropBlurIntensity: CGFloat = 0.2
    /// The lifted view's rounding and the panel's.
    public static let previewCornerRadius: CGFloat = 16
    public static let menuCornerRadius: CGFloat = 24
}

/// Where the lifted view and the panel go. Kept pure so it can be unit tested.
public struct LiquidGlassContextMenuLayout: Equatable {
    public static let menuWidth: CGFloat = 250
    /// Between the lifted view and the panel (iOS 26: ~17 pt).
    public static let spacing: CGFloat = 17
    /// From the safe area's edges.
    public static let margin: CGFloat = 8

    public var previewFrame: CGRect
    public var menuFrame: CGRect
    public var menuIsBelow: Bool
    /// Where along its edge next to the view the panel grows from, 0…1.
    public var menuAnchorX: CGFloat

    /// - Parameters:
    ///   - sourceFrame: Where the view is on screen.
    ///   - previewSize: The lifted view's size (the source's own, or the custom preview's).
    ///   - menuSize: The panel's natural size (its width is `menuWidth`).
    ///   - touchX: Where the finger was; iOS 26 centres the panel there, under the view. `nil`: the
    ///     view's centre (VoiceOver).
    public init(
        sourceFrame: CGRect,
        previewSize: CGSize,
        menuSize: CGSize,
        bounds: CGRect,
        safeInsets: UIEdgeInsets,
        touchX: CGFloat? = nil
    ) {
        let minX = bounds.minX + safeInsets.left + Self.margin
        let maxX = bounds.maxX - safeInsets.right - Self.margin
        let minY = bounds.minY + safeInsets.top + Self.margin
        let maxY = bounds.maxY - safeInsets.bottom - Self.margin

        // The lifted view: centred where the view is, kept on screen.
        let width = min(previewSize.width, maxX - minX)
        let height = previewSize.height
        var preview = CGRect(
            x: min(max(sourceFrame.midX - width / 2, minX), max(minX, maxX - width)),
            y: sourceFrame.midY - height / 2,
            width: width,
            height: height
        )
        preview.origin.y = min(max(preview.minY, minY), max(minY, maxY - height))

        let menuWidth = min(Self.menuWidth, maxX - minX)
        let menuHeight = min(menuSize.height, maxY - minY)
        // Centred on the finger, but kept under the view and on screen.
        let centre = touchX ?? preview.midX
        var menuX = centre - menuWidth / 2
        if preview.width >= menuWidth {
            menuX = min(max(menuX, preview.minX), preview.maxX - menuWidth)
        } else {
            menuX = preview.midX - menuWidth / 2
        }
        menuX = min(max(menuX, minX), max(minX, maxX - menuWidth))
        menuAnchorX = menuWidth > 0 ? min(max((centre - menuX) / menuWidth, 0), 1) : 0.5

        if preview.maxY + Self.spacing + menuHeight <= maxY {
            menuIsBelow = true
        } else if preview.minY - Self.spacing - menuHeight >= minY {
            menuIsBelow = false
        } else {
            // Fits neither way: the view moves up to make room below (as far as the top allows).
            menuIsBelow = true
            let overflow = preview.maxY + Self.spacing + menuHeight - maxY
            preview.origin.y = max(minY, preview.minY - overflow)
        }
        let menuY = menuIsBelow ? preview.maxY + Self.spacing : preview.minY - Self.spacing - menuHeight
        let shownHeight = menuIsBelow ? max(0, min(menuHeight, maxY - menuY)) : menuHeight
        previewFrame = preview
        menuFrame = CGRect(x: menuX, y: menuY, width: menuWidth, height: shownHeight)
    }

    /// The point on the panel's edge next to the view, under the finger: it grows out of there.
    public var menuAnchor: UnitPoint {
        UnitPoint(x: menuAnchorX, y: menuIsBelow ? 0 : 1)
    }
}

// MARK: - Host

struct LiquidGlassContextMenuHost<Content: View, MenuItems: View, Preview: View>: View {
    let content: Content
    let menuItems: MenuItems
    let preview: Preview?

    @Environment(\.liquidGlassRendering) private var rendering
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.font) private var font

    @State private var isPresented = false
    /// Bumped by VoiceOver's "Show Menu" action; the presenter opens on a change.
    @State private var openRequest = 0
    /// Grows while the finger rests on the view, before the menu opens.
    @State private var pressScale: CGFloat = 1

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            systemMenu
        } else {
            customMenu
        }
        #else
        customMenu
        #endif
    }

    @ViewBuilder
    private var systemMenu: some View {
        if let preview {
            content.contextMenu { menuItems } preview: { preview }
        } else {
            content.contextMenu { menuItems }
        }
    }

    private var customMenu: some View {
        content
            // The lifted picture stands in for the view while the menu is open.
            .opacity(isPresented ? 0 : 1)
            // A button underneath would still run when the finger lifts after the long press (SwiftUI
            // ignores the press's touch cancelling); disabled, it doesn't. Hidden meanwhile, so the
            // disabled look never shows.
            .disabled(isPresented)
            .background(
                LiquidGlassContextMenuPresenter(
                    isPresented: isPresented,
                    openRequest: openRequest,
                    items: environmentPassed(menuItems.buttonStyle(LiquidGlassMenuRowStyle())),
                    preview: preview.map { environmentPassed($0) },
                    colorScheme: colorScheme,
                    onPress: setPressed,
                    onOpen: {
                        isPresented = true
                        // Hidden now; back at rest for when it shows again.
                        var instant = Transaction()
                        instant.disablesAnimations = true
                        withTransaction(instant) { pressScale = 1 }
                    },
                    onClosed: { isPresented = false }
                )
            )
            .scaleEffect(pressScale)
            .accessibilityAction(named: Text("Show Menu")) { openRequest += 1 }
    }

    private func setPressed(_ isPressed: Bool) {
        let motion = LiquidGlassContextMenuMotion.self
        withAnimation(isPressed ? motion.pressAnimation : motion.pressReleaseAnimation) {
            pressScale = isPressed ? motion.pressScale : 1
        }
    }

    /// The overlay is its own view tree: it gets this place's environment passed on.
    private func environmentPassed<V: View>(_ view: V) -> some View {
        view
            .environment(\.colorScheme, colorScheme)
            .environment(\.layoutDirection, layoutDirection)
            .environment(\.locale, locale)
            .environment(\.dynamicTypeSize, dynamicTypeSize)
            .environment(\.font, font)
            .environment(\.liquidGlassRendering, rendering)
    }
}

// MARK: - Presenter

/// Sits behind the view: watches for the long press in its window, takes the picture, and adds the
/// overlay on top of the window.
private struct LiquidGlassContextMenuPresenter<Items: View, Preview: View>: UIViewRepresentable {
    let isPresented: Bool
    let openRequest: Int
    let items: Items
    let preview: Preview?
    let colorScheme: ColorScheme
    let onPress: (Bool) -> Void
    let onOpen: () -> Void
    let onClosed: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.onWindowChange = { [weak coordinator = context.coordinator] window in
            coordinator?.attach(to: window)
        }
        context.coordinator.anchor = view
        return view
    }

    func updateUIView(_ uiView: AnchorView, context: Context) {
        let coordinator = context.coordinator
        coordinator.items = items
        coordinator.preview = preview
        coordinator.colorScheme = colorScheme
        coordinator.onPress = onPress
        coordinator.onOpen = onOpen
        coordinator.onClosed = onClosed
        if openRequest != coordinator.lastOpenRequest {
            coordinator.lastOpenRequest = openRequest
            // Not inside SwiftUI's update: opening changes the host's state.
            if openRequest > 0 { DispatchQueue.main.async { coordinator.open(touchX: nil) } }
        }
        if !isPresented, coordinator.isShowing, !coordinator.isOpening {
            // Closed from outside (e.g. the view went away): no animation to wait for.
            coordinator.removeOverlay()
        }
    }

    static func dismantleUIView(_ uiView: AnchorView, coordinator: Coordinator) {
        coordinator.attach(to: nil)
        coordinator.removeOverlay()
    }

    final class AnchorView: UIView {
        var onWindowChange: ((UIWindow?) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            onWindowChange?(window)
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var anchor: AnchorView?
        var items: Items?
        var preview: Preview?
        var colorScheme: ColorScheme = .light
        var onPress: (Bool) -> Void = { _ in }
        var onOpen: () -> Void = {}
        var onClosed: () -> Void = {}
        var lastOpenRequest = 0
        private(set) var isShowing = false
        /// Between the long press and SwiftUI hiding the view (the state change is a turn away).
        private(set) var isOpening = false

        private var recognizer: UILongPressGestureRecognizer?
        private weak var recognizerWindow: UIWindow?
        private var host: UIHostingController<AnyView>?
        /// The menu opening once the press has lasted long enough; cancelled if the finger lifts or moves.
        private var pendingOpen: DispatchWorkItem?
        private var pressStart: CGPoint = .zero
        private var isPressing = false

        func attach(to window: UIWindow?) {
            if let recognizer, recognizerWindow !== window {
                recognizer.view?.removeGestureRecognizer(recognizer)
                self.recognizer = nil
            }
            guard let window, recognizer == nil else { return }
            let press = UILongPressGestureRecognizer(target: self, action: #selector(handlePress(_:)))
            // Noticed early so the view can grow while the finger rests; the menu opens later
            // (`pressDuration`). A short tap still reaches the view: its touches aren't cancelled here,
            // and its own gestures are cancelled only when the menu opens.
            press.minimumPressDuration = LiquidGlassContextMenuMotion.pressBeginDelay
            press.allowableMovement = 10
            press.cancelsTouchesInView = false
            press.delegate = self
            window.addGestureRecognizer(press)
            recognizer = press
            recognizerWindow = window
        }

        @objc private func handlePress(_ recognizer: UILongPressGestureRecognizer) {
            guard let window = recognizer.view as? UIWindow else { return }
            let location = recognizer.location(in: window)
            switch recognizer.state {
            case .began:
                guard !LiquidGlassContextMenuState.isAnyOpen else { return }
                pressStart = location
                isPressing = true
                onPress(true)
                let open = DispatchWorkItem { [weak self, weak recognizer, weak window] in
                    guard let self, let recognizer, let window, self.isPressing else { return }
                    self.pendingOpen = nil
                    self.isPressing = false
                    let point = recognizer.location(in: window)
                    Self.cancelOtherGestures(at: point, in: window, except: recognizer)
                    self.open(touchX: point.x)
                }
                pendingOpen = open
                let wait = LiquidGlassContextMenuMotion.pressDuration - LiquidGlassContextMenuMotion.pressBeginDelay
                DispatchQueue.main.asyncAfter(deadline: .now() + wait, execute: open)
            case .changed:
                // Scrolling or dragging away: no menu.
                if hypot(location.x - pressStart.x, location.y - pressStart.y) > 10 { cancelPress() }
            case .ended, .cancelled, .failed:
                cancelPress()
            default:
                break
            }
        }

        /// The finger lifted or moved before the menu opened: the view settles back.
        private func cancelPress() {
            pendingOpen?.cancel()
            pendingOpen = nil
            guard isPressing else { return }
            isPressing = false
            onPress(false)
        }

        /// SwiftUI's buttons and taps run on their own recognizers (iOS 18+), which `cancelsTouchesInView`
        /// doesn't reach: without this, lifting the finger after the menu opened still ran the button.
        /// Turning a recognizer off and on cancels what it's tracking.
        private static func cancelOtherGestures(at point: CGPoint, in window: UIWindow, except own: UIGestureRecognizer) {
            var view = window.hitTest(point, with: nil)
            while let current = view {
                for other in current.gestureRecognizers ?? [] where other !== own && other.isEnabled {
                    other.isEnabled = false
                    other.isEnabled = true
                }
                view = current.superview
            }
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard !LiquidGlassContextMenuState.isAnyOpen, let anchor, let window = anchor.window,
                  anchor.bounds.width > 0, anchor.bounds.height > 0 else { return false }
            let frame = anchor.convert(anchor.bounds, to: window)
            return frame.contains(gestureRecognizer.location(in: window))
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            // Everything carries on until the press fires: SwiftUI's own button gesture, which begins on
            // touch down, would otherwise keep the press from ever firing. When it fires, the others
            // under the finger are cancelled (`cancelOtherGestures`).
            true
        }

        func open(touchX: CGFloat?) {
            guard !LiquidGlassContextMenuState.isAnyOpen, let anchor, let window = anchor.window, let items else { return }
            // As drawn now: grown by the press, if there was one.
            let sourceFrame = anchor.convert(anchor.bounds, to: window)
            guard sourceFrame.width > 0, sourceFrame.height > 0 else { return }
            // Where the view rests (the press's growth taken out), for settling back on close.
            let restSize = CGSize(width: anchor.bounds.width, height: anchor.bounds.height)
            let restFrame = CGRect(
                x: sourceFrame.midX - restSize.width / 2, y: sourceFrame.midY - restSize.height / 2,
                width: restSize.width, height: restSize.height
            )
            let snapshot = Self.snapshot(of: sourceFrame, in: window)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            LiquidGlassContextMenuState.isAnyOpen = true
            isOpening = true
            isShowing = true
            window.endEditing(true)

            let overlay = LiquidGlassContextMenuOverlay(
                sourceFrame: sourceFrame,
                restFrame: restFrame,
                touchX: touchX,
                snapshot: snapshot,
                preview: preview,
                safeInsets: window.safeAreaInsets,
                items: items,
                onClosed: { [weak self] in self?.finishClosing() }
            )
            let host = UIHostingController(rootView: AnyView(overlay))
            host.view.backgroundColor = .clear
            host.view.frame = window.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            host.view.accessibilityViewIsModal = true
            host.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light
            window.addSubview(host.view)
            self.host = host
            onOpen()
            DispatchQueue.main.async { [weak self] in self?.isOpening = false }
        }

        private func finishClosing() {
            removeOverlay()
            onClosed()
        }

        func removeOverlay() {
            guard isShowing else { return }
            host?.view.removeFromSuperview()
            host = nil
            isShowing = false
            isOpening = false
            LiquidGlassContextMenuState.isAnyOpen = false
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }

        /// What's on screen in `frame` now (the view, as drawn, with whatever is behind it).
        private static func snapshot(of frame: CGRect, in window: UIWindow) -> UIImage? {
            let format = UIGraphicsImageRendererFormat()
            format.scale = window.screen.scale
            let renderer = UIGraphicsImageRenderer(bounds: frame, format: format)
            return renderer.image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
            }
        }
    }
}

/// One context menu at a time, app-wide.
@MainActor
enum LiquidGlassContextMenuState {
    static var isAnyOpen = false
}

// MARK: - Overlay

/// The open context menu: the blurred, dimmed screen, the lifted view and the glass panel of rows.
struct LiquidGlassContextMenuOverlay<Items: View, Preview: View>: View {
    /// Where the view is drawn as the menu opens (grown by the press)...
    let sourceFrame: CGRect
    /// ...and where it rests, for settling back on close.
    let restFrame: CGRect
    let touchX: CGFloat?
    let snapshot: UIImage?
    let preview: Preview?
    let safeInsets: UIEdgeInsets
    let items: Items
    let onClosed: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var isOpen = false
    @State private var isClosing = false
    @State private var menuSize: CGSize?
    @State private var customPreviewSize: CGSize?

    private typealias Motion = LiquidGlassContextMenuMotion
    private typealias Layout = LiquidGlassContextMenuLayout
    /// The panel's height with no rows: its vertical padding only.
    private static var emptyMenuHeight: CGFloat { 17 }

    var body: some View {
        GeometryReader { proxy in
            let layout = layout(in: CGRect(origin: .zero, size: proxy.size))
            ZStack(alignment: .topLeading) {
                backdrop
                previewLayer(layout)
                menuPanel(layout)
            }
        }
        .ignoresSafeArea()
        .environment(\.liquidGlassMenuDismiss, LiquidGlassMenuDismissAction(action: close))
        .background(measuringPass)
        .onPreferenceChange(LiquidGlassContextMenuSizesKey.self) { sizes in
            if let menu = sizes.menu, menu.height > 0, menu.height <= Self.emptyMenuHeight, !isOpen, !isClosing {
                // No rows (e.g. a menu whose items are all conditional): like the system, no menu.
                isClosing = true
                onClosed()
                return
            }
            if let menu = sizes.menu, menu.height > 0 { menuSize = menu }
            if let custom = sizes.preview, custom.height > 0 { customPreviewSize = custom }
            openIfMeasured()
        }
        .accessibilityAction(.escape) { close() }
    }

    /// Lifted: the view at `liftScale` of its resting size, or the custom preview's own size.
    private var previewSize: CGSize? {
        let lift = Motion.liftScale
        return preview == nil
            ? CGSize(width: restFrame.width * lift, height: restFrame.height * lift)
            : customPreviewSize
    }

    /// Where the picture is while closed: where it was drawn when opening, where it rests when closing.
    private var closedFrame: CGRect { isClosing ? restFrame : sourceFrame }

    private func layout(in bounds: CGRect) -> Layout? {
        guard let menuSize, let previewSize else { return nil }
        return Layout(
            sourceFrame: restFrame, previewSize: previewSize, menuSize: menuSize,
            bounds: bounds, safeInsets: safeInsets, touchX: touchX
        )
    }

    // MARK: Pieces

    private var backdrop: some View {
        ZStack {
            // iOS 26 blurs lightly; what's behind stays recognisable. A material stopped part-way
            // (`backdropBlurIntensity`); SwiftUI's thinnest material blurred far more.
            PartialBlurView(
                style: colorScheme == .dark ? .systemUltraThinMaterialDark : .systemUltraThinMaterialLight,
                intensity: Motion.backdropBlurIntensity
            )
            Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08)
        }
        .opacity(isOpen ? 1 : 0)
        .animation(isOpen ? Motion.backdropInAnimation : Motion.backdropOutAnimation, value: isOpen)
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityHidden(true)
    }

    /// The picture of the view, lifting from its place; a custom preview grows out of it.
    @ViewBuilder
    private func previewLayer(_ layout: Layout?) -> some View {
        let target = layout?.previewFrame ?? closedFrame
        let radius = isOpen ? Motion.previewCornerRadius : 0
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack(alignment: .topLeading) {
            if let snapshot {
                let frame = (isOpen && preview == nil) ? target : closedFrame
                Image(uiImage: snapshot)
                    .resizable()
                    .frame(width: frame.width, height: frame.height)
                    .clipShape(shape)
                    .opacity(preview != nil && isOpen ? 0 : 1)
                    .offset(x: frame.minX, y: frame.minY)
            }
            if let preview, let customPreviewSize {
                let start = Self.fitted(customPreviewSize, in: closedFrame)
                let frame = isOpen ? target : start
                preview
                    .frame(width: customPreviewSize.width, height: customPreviewSize.height)
                    .scaleEffect(frame.width / max(customPreviewSize.width, 1), anchor: .topLeading)
                    .frame(width: frame.width, height: frame.height, alignment: .topLeading)
                    .clipShape(RoundedRectangle(cornerRadius: Motion.previewCornerRadius, style: .continuous))
                    .opacity(isOpen ? 1 : 0)
                    .offset(x: frame.minX, y: frame.minY)
            }
        }
        .shadow(color: .black.opacity(isOpen ? 0.18 : 0), radius: 24, y: 10)
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func menuPanel(_ layout: Layout?) -> some View {
        if let layout {
            let shape = RoundedRectangle(cornerRadius: Motion.menuCornerRadius, style: .continuous)
            ViewThatFits(in: .vertical) {
                rows
                ScrollView { rows }
            }
            .frame(width: layout.menuFrame.width, height: layout.menuFrame.height)
            .liquidGlassEffect(.regular, in: shape)
            .scaleEffect(isOpen ? 1 : 0.4, anchor: layout.menuAnchor)
            .animation(isOpen ? Motion.menuOpenAnimation : Motion.menuCloseAnimation, value: isOpen)
            .opacity(isOpen ? 1 : 0)
            .animation(isOpen ? .easeOut(duration: 0.15) : Motion.menuCloseAnimation, value: isOpen)
            .offset(x: layout.menuFrame.minX, y: layout.menuFrame.minY)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) { items }
            .padding(.vertical, 8)
    }

    /// Never drawn: the panel's natural size at its width, and the custom preview's own size.
    private var measuringPass: some View {
        ZStack {
            rows
                .frame(width: Layout.menuWidth)
                .fixedSize(horizontal: false, vertical: true)
                .background(GeometryReader { proxy in
                    Color.clear.preference(
                        key: LiquidGlassContextMenuSizesKey.self,
                        value: LiquidGlassContextMenuSizes(menu: proxy.size)
                    )
                })
            if let preview {
                preview
                    .fixedSize()
                    .background(GeometryReader { proxy in
                        Color.clear.preference(
                            key: LiquidGlassContextMenuSizesKey.self,
                            value: LiquidGlassContextMenuSizes(preview: proxy.size)
                        )
                    })
            }
        }
        .hidden()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Open and close

    private func openIfMeasured() {
        guard !isOpen, !isClosing, menuSize != nil, previewSize != nil else { return }
        DispatchQueue.main.async {
            withAnimation(Motion.openAnimation) { isOpen = true }
        }
    }

    private func close() {
        guard !isClosing else { return }
        isClosing = true
        withAnimation(Motion.closeAnimation) { isOpen = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + Motion.closeDuration) { onClosed() }
    }

    /// `size` scaled to fit inside `frame`, centred on it.
    private static func fitted(_ size: CGSize, in frame: CGRect) -> CGRect {
        guard size.width > 0, size.height > 0 else { return frame }
        let scale = min(frame.width / size.width, frame.height / size.height)
        let width = size.width * scale
        let height = size.height * scale
        return CGRect(x: frame.midX - width / 2, y: frame.midY - height / 2, width: width, height: height)
    }
}

private struct LiquidGlassContextMenuSizes: Equatable {
    var menu: CGSize?
    var preview: CGSize?
}

private struct LiquidGlassContextMenuSizesKey: PreferenceKey {
    static let defaultValue = LiquidGlassContextMenuSizes()

    static func reduce(value: inout LiquidGlassContextMenuSizes, nextValue: () -> LiquidGlassContextMenuSizes) {
        let next = nextValue()
        if let menu = next.menu { value.menu = menu }
        if let preview = next.preview { value.preview = preview }
    }
}
