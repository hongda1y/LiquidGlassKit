// LiquidGlassList.swift — iOS 26's inset grouped list look for iOS 16–25.

import SwiftUI
import UIKit

/// iOS 26's inset grouped list numbers, measured from the system list on iOS 26 vs iOS 18 (iPhone 17 Pro).
public enum LiquidGlassListLayout {
    /// Section corners: ~26 pt on iOS 26 (~10 pt before).
    public static let sectionCornerRadius: CGFloat = 26
    /// The section's margin from the screen edge: 16 pt on iOS 26 (20 pt before). iOS 17+ below iOS 26.
    public static let horizontalMargin: CGFloat = 16
    /// A one-line text row: ~52 pt on iOS 26 (44 pt before).
    public static let minRowHeight: CGFloat = 52
    /// Space above and below a row's content on iOS 26: a 32 pt icon row is 62 pt tall, a one-line text
    /// row 52 pt (44 pt rows before).
    public static let rowVerticalPadding: CGFloat = 15
    /// A row's insets: the content, chevron and switches 16 pt from the section's edges (20 pt before).
    /// Top and bottom are 0 and the space is padding inside the row instead: iOS 18 ignored 15 pt vertical
    /// insets (rows stayed 52 pt) and grew its own default insets around padded content (78 pt rows), but
    /// adds nothing with zero vertical insets.
    public static let rowInsets = EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16)
}

public extension View {
    /// iOS 26's inset grouped list: the system `.insetGrouped` list on iOS 26 and later. Below it (or under
    /// `.liquidGlassRendering(.custom)`): the same list with iOS 26's margin and minimum row height, and
    /// `LiquidGlassSection`s inside it get iOS 26's round corners and taller rows.
    func liquidGlassListStyle() -> some View {
        modifier(LiquidGlassListStyleModifier())
    }
}

private struct LiquidGlassListStyleModifier: ViewModifier {
    @Environment(\.liquidGlassRendering) private var rendering

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), rendering == .automatic {
            content.listStyle(.insetGrouped)
        } else {
            margins(
                content
                    .listStyle(.insetGrouped)
                    .environment(\.defaultMinListRowHeight, LiquidGlassListLayout.minRowHeight)
                    .environment(\.liquidGlassListFallback, true)
            )
        }
    }

    @ViewBuilder
    private func margins(_ list: some View) -> some View {
        if #available(iOS 17.0, *) {
            list.contentMargins(.horizontal, LiquidGlassListLayout.horizontalMargin, for: .scrollContent)
        } else {
            list
        }
    }
}

/// A list section with iOS 26's look, for a list styled with `.liquidGlassListStyle()`.
///
/// iOS 26+ (or outside such a list): a plain `Section`. Below iOS 26: each row gets a background with
/// iOS 26's 26 pt corners at the section's top and bottom and, with `adjustsRows` (the default), iOS 26's
/// row spacing (`LiquidGlassListLayout.rowVerticalPadding`, `rowInsets`).
///
/// The section sets each row's `listRowBackground`, so don't set one on its rows (a section of clear rows
/// stays a plain `Section`). With `adjustsRows` it also sets each row's `listRowInsets`: rows that set
/// their own (cards, key-value rows) keep them on iOS 26 too, so pass `adjustsRows: false` for those and
/// only the corners change.
public struct LiquidGlassSection<Content: View, Header: View, Footer: View>: View {
    private let adjustsRows: Bool
    private let content: Content
    private let header: Header
    private let footer: Footer

    @Environment(\.liquidGlassListFallback) private var isFallback

    public init(
        adjustsRows: Bool = true,
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Header,
        @ViewBuilder footer: () -> Footer
    ) {
        self.adjustsRows = adjustsRows
        self.content = content()
        self.header = header()
        self.footer = footer()
    }

    public var body: some View {
        if isFallback {
            Section {
                _VariadicView.Tree(LiquidGlassSectionRows(adjustsRows: adjustsRows)) { content }
            } header: {
                header
            } footer: {
                footer
            }
        } else {
            Section {
                content
            } header: {
                header
            } footer: {
                footer
            }
        }
    }
}

public extension LiquidGlassSection where Footer == EmptyView {
    init(
        adjustsRows: Bool = true,
        @ViewBuilder content: () -> Content,
        @ViewBuilder header: () -> Header
    ) {
        self.init(adjustsRows: adjustsRows, content: content, header: header) { EmptyView() }
    }

    /// Like `Section(header:content:)`.
    init(
        header: Header,
        adjustsRows: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.init(adjustsRows: adjustsRows, content: content, header: { header }, footer: { EmptyView() })
    }
}

public extension LiquidGlassSection where Header == EmptyView, Footer == EmptyView {
    init(adjustsRows: Bool = true, @ViewBuilder content: () -> Content) {
        self.init(adjustsRows: adjustsRows, content: content, header: { EmptyView() }, footer: { EmptyView() })
    }
}

// MARK: - Rows

/// Gives each row of a section (ForEach and conditionals resolved) its place-aware background.
private struct LiquidGlassSectionRows: _VariadicView_MultiViewRoot {
    let adjustsRows: Bool

    func body(children: _VariadicView.Children) -> some View {
        let firstID = children.first?.id
        let lastID = children.last?.id
        ForEach(children) { child in
            child
                .modifier(LiquidGlassRowInsets(isEnabled: adjustsRows))
                .listRowBackground(
                    LiquidGlassRowShape(roundsTop: child.id == firstID, roundsBottom: child.id == lastID)
                        .fill(Color(uiColor: .secondarySystemGroupedBackground))
                )
        }
    }
}

/// iOS 26's row insets, or the row's own (`adjustsRows: false`).
private struct LiquidGlassRowInsets: ViewModifier {
    let isEnabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isEnabled {
            content
                .padding(.vertical, LiquidGlassListLayout.rowVerticalPadding)
                .listRowInsets(LiquidGlassListLayout.rowInsets)
        } else {
            content
        }
    }
}

/// A row's background: rounded at the top for a section's first row, at the bottom for its last.
struct LiquidGlassRowShape: Shape {
    let roundsTop: Bool
    let roundsBottom: Bool

    func path(in rect: CGRect) -> Path {
        var corners: UIRectCorner = []
        if roundsTop { corners.formUnion([.topLeft, .topRight]) }
        if roundsBottom { corners.formUnion([.bottomLeft, .bottomRight]) }
        guard !corners.isEmpty else { return Path(rect) }
        let radius = min(LiquidGlassListLayout.sectionCornerRadius, rect.height / (roundsTop && roundsBottom ? 2 : 1))
        return Path(UIBezierPath(
            roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius)
        ).cgPath)
    }
}

// MARK: - Environment

private struct LiquidGlassListFallbackKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Inside a `.liquidGlassListStyle()` list drawn below iOS 26.
    var liquidGlassListFallback: Bool {
        get { self[LiquidGlassListFallbackKey.self] }
        set { self[LiquidGlassListFallbackKey.self] = newValue }
    }
}
