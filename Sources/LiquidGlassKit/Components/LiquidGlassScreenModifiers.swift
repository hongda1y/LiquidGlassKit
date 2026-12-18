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
