// LiquidGlassMenuRows.swift — where a glass menu opens, and how its rows look.

import SwiftUI
import UIKit

/// Where the menu panel goes, in the window's coordinates. Kept pure so it can be unit tested.
///
/// Like iOS 26, the panel grows out of the button and covers it: it opens downward from the button's top
/// edge, or upward from its bottom edge when there's more room above. It keeps the button's leading
/// edge when the button is in the left half of the screen, its trailing edge otherwise, and stays
/// inside the safe area.
public struct LiquidGlassMenuLayout: Equatable {
    public static let preferredWidth: CGFloat = 250
    /// Distance from the safe area's edges.
    public static let margin: CGFloat = 8
    /// Opens downward whenever at least this much room is below, even if there's more above.
    public static let comfortableHeight: CGFloat = 260

    public var opensDownward: Bool
    /// The panel's x and width, and the band it may fill vertically (it hugs the top of the band when
    /// opening downward, the bottom when opening upward).
    public var region: CGRect

    public init(labelFrame: CGRect, bounds: CGRect, safeInsets: UIEdgeInsets) {
        let minX = bounds.minX + safeInsets.left + Self.margin
        let maxX = bounds.maxX - safeInsets.right - Self.margin
        let minY = bounds.minY + safeInsets.top + Self.margin
        let maxY = bounds.maxY - safeInsets.bottom - Self.margin

        let width = max(0, min(Self.preferredWidth, maxX - minX))
        let preferredX = labelFrame.midX <= bounds.midX ? labelFrame.minX : labelFrame.maxX - width
        let originX = min(max(preferredX, minX), max(minX, maxX - width))

        let topOfBand = min(max(labelFrame.minY, minY), maxY)
        let bottomOfBand = max(min(labelFrame.maxY, maxY), minY)
        let roomBelow = maxY - topOfBand
        let roomAbove = bottomOfBand - minY
        opensDownward = roomBelow >= Self.comfortableHeight || roomBelow >= roomAbove
        region = opensDownward
            ? CGRect(x: originX, y: topOfBand, width: width, height: max(0, roomBelow))
            : CGRect(x: originX, y: minY, width: width, height: max(0, roomAbove))
    }

    /// Where the rows grow from: the button's centre, relative to the band.
    public func growAnchor(for labelFrame: CGRect) -> UnitPoint {
        guard region.width > 0, region.height > 0 else { return opensDownward ? .top : .bottom }
        let xValue = min(max((labelFrame.midX - region.minX) / region.width, 0), 1)
        return UnitPoint(x: xValue, y: opensDownward ? 0 : 1)
    }
}

// MARK: - Rows

/// Turns the menu's buttons into rows; tapping one runs its action, then closes the menu.
struct LiquidGlassMenuRowStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        LiquidGlassMenuRow(configuration: configuration)
    }
}

private struct LiquidGlassMenuRow: View {
    let configuration: PrimitiveButtonStyleConfiguration

    @Environment(\.liquidGlassMenuDismiss) private var dismiss

    var body: some View {
        Button(role: configuration.role) {
            configuration.trigger()
            dismiss?()
        } label: {
            configuration.label
                .labelStyle(LiquidGlassMenuLabelStyle())
        }
        .buttonStyle(LiquidGlassMenuRowPressStyle(isDestructive: configuration.role == .destructive))
    }
}

/// Icon on the leading side in a fixed column, like iOS 26 menus, so titles line up.
private struct LiquidGlassMenuLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.icon
                .frame(width: 22)
            configuration.title
            Spacer(minLength: 0)
        }
    }
}

private struct LiquidGlassMenuRowPressStyle: ButtonStyle {
    let isDestructive: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body)
            .foregroundStyle(isDestructive ? Color.red : Color.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.1 : 0))
                    .padding(.horizontal, 6)
            )
    }
}

// MARK: - Dismiss

/// Closes the glass menu that shows this view; `nil` outside one.
struct LiquidGlassMenuDismissAction {
    let action: () -> Void

    func callAsFunction() {
        action()
    }
}

private struct LiquidGlassMenuDismissKey: EnvironmentKey {
    static let defaultValue: LiquidGlassMenuDismissAction? = nil
}

extension EnvironmentValues {
    var liquidGlassMenuDismiss: LiquidGlassMenuDismissAction? {
        get { self[LiquidGlassMenuDismissKey.self] }
        set { self[LiquidGlassMenuDismissKey.self] = newValue }
    }
}
