// LiquidGlassScreenModifiers.swift — iOS 26's safe-area bar and zoom navigation transition for iOS 16+.

import SwiftUI

// MARK: - Safe area bar

public extension View {
    /// A bar pinned to the top or bottom edge, like iOS 26's `safeAreaBar`: content scrolls under it and
    /// gets the bar's height as safe area.
    ///
    /// iOS 26+: the system `safeAreaBar` (with the system scroll edge effect under it). Below it:
    /// `safeAreaInset`, the same layout without the edge effect.
    func liquidGlassSafeAreaBar<Bar: View>(
        edge: VerticalEdge,
        alignment: HorizontalAlignment = .center,
        spacing: CGFloat? = nil,
        @ViewBuilder content: () -> Bar
    ) -> some View {
        modifier(LiquidGlassSafeAreaBarModifier(edge: edge, alignment: alignment, spacing: spacing, bar: content()))
    }
}

private struct LiquidGlassSafeAreaBarModifier<Bar: View>: ViewModifier {
    let edge: VerticalEdge
    let alignment: HorizontalAlignment
    let spacing: CGFloat?
    let bar: Bar

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.safeAreaBar(edge: edge, alignment: alignment, spacing: spacing) { bar }
        } else {
            content.safeAreaInset(edge: edge, alignment: alignment, spacing: spacing) { bar }
        }
        #else
        content.safeAreaInset(edge: edge, alignment: alignment, spacing: spacing) { bar }
        #endif
    }
}

// MARK: - Zoom navigation transition

public extension View {
    /// Marks this view as where a zoom transition starts (`liquidGlassZoomTransition(sourceID:in:)` on
    /// the pushed or presented screen), like `matchedTransitionSource(id:in:)`.
    ///
    /// iOS 26+: the system source. iOS 18–25: the system clips a source to its frame, which cut glass
    /// buttons square while they zoom on press (and their shadow), so an invisible view of the same size
    /// behind this one is marked instead, clipped to a capsule so the screen zooms out of a round shape.
    /// Below iOS 18: nothing (no zoom transition).
    func liquidGlassTransitionSource<ID: Hashable>(id: ID, in namespace: Namespace.ID) -> some View {
        modifier(LiquidGlassTransitionSourceModifier(id: id, namespace: namespace))
    }

    /// Zooms this screen out of the view marked with `liquidGlassTransitionSource(id:in:)`, like
    /// `.navigationTransition(.zoom(sourceID:in:))`. Interactive dismissal is off, so the screen only
    /// closes from its own buttons. iOS 18+; nothing below it.
    func liquidGlassZoomTransition<ID: Hashable>(sourceID: ID, in namespace: Namespace.ID) -> some View {
        modifier(LiquidGlassZoomTransitionModifier(sourceID: sourceID, namespace: namespace))
    }
}

private struct LiquidGlassTransitionSourceModifier<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.matchedTransitionSource(id: id, in: namespace)
        } else if #available(iOS 18.0, *) {
            content.background(
                Color.clear.matchedTransitionSource(id: id, in: namespace) { source in
                    // Only `RoundedRectangle` is allowed here; a radius past half the height draws a capsule.
                    source.clipShape(RoundedRectangle(cornerRadius: 999, style: .circular))
                }
            )
        } else {
            content
        }
    }
}

private struct LiquidGlassZoomTransitionModifier<ID: Hashable>: ViewModifier {
    let sourceID: ID
    let namespace: Namespace.ID

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .navigationTransition(.zoom(sourceID: sourceID, in: namespace))
                .interactiveDismissDisabled()
        } else {
            content
        }
    }
}

// MARK: - Leading title item

/// A custom title (a greeting, an avatar) at the leading edge of the bar, where iOS 26 puts the
/// principal item of a bar with `.toolbarRole(.editor)`. Use it in place of a principal item.
///
/// ```swift
/// .toolbar {
///     LiquidGlassLeadingTitle { ProfileHeader() }
/// }
/// .toolbarRole(.editor)
/// ```
///
/// iOS 26+: a `.principal` item (the editor role moves it to the leading edge). Below it the editor
/// role leaves the principal item centred, so the content goes in the leading slot instead and an
/// empty principal item keeps the screen's navigation title from showing in the middle.
public struct LiquidGlassLeadingTitle<Content: View>: ToolbarContent {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some ToolbarContent {
        ToolbarItem(placement: Self.usesPrincipal ? .principal : .navigationBarLeading) {
            content
        }
        if !Self.usesPrincipal {
            // Takes the centre so the screen's navigation title doesn't show there.
            ToolbarItem(placement: .principal) {
                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityHidden(true)
            }
        }
    }

    private static var usesPrincipal: Bool {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }
}
