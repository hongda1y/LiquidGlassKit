// LiquidGlassMenu.swift — iOS 26's glass menu, whose button's glass grows into the menu, for iOS 16+.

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
        .background(
            LiquidGlassMenuPresenter(
                isPresented: $isPresented,
                content: overlayContent
            )
        )
        .accessibilityAddTraits(isPresented ? [.isSelected] : [])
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
    @Binding var isPresented: Bool
    let content: Content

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
            onClosed: { isPresented = false }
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
    private static var openAnimation: Animation { .spring(response: 0.42, dampingFraction: 0.78) }
    private static var closeAnimation: Animation { .spring(response: 0.34, dampingFraction: 0.9) }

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
        let frame = isOpen ? target : labelFrame
        let radius = isOpen ? Self.cornerRadius : min(labelFrame.width, labelFrame.height) / 2
        return Color.clear
            .frame(width: frame.width, height: frame.height)
            .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .offset(x: frame.minX, y: frame.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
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
        .scaleEffect(isOpen ? 1 : 0.6, anchor: layout.growAnchor(for: labelFrame))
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
        // After the glass is back in the label (iOS 16 has no animation completion).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { onClosed() }
    }
}

/// The panel's laid-out size.
private struct LiquidGlassMenuPanelSizeKey: PreferenceKey {
    static let defaultValue: CGSize? = nil

    static func reduce(value: inout CGSize?, nextValue: () -> CGSize?) {
        value = nextValue() ?? value
    }
}
