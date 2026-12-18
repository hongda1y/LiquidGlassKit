// LiquidGlassSheet.swift — iOS 26's inset glass sheet background for iOS 16.4+.

import SwiftUI
import UIKit

public extension View {
    /// Gives the sheet showing this view iOS 26's look: at a partial height it floats as glass, inset
    /// from the screen's sides and bottom; dragged toward full height it grows flush with the edges and
    /// turns opaque (`opaqueColor`). Put it on the sheet's content, next to `.presentationDetents`.
    ///
    /// iOS 26+: the system sheet (already glass), whatever `liquidGlassRendering` says — the kit can't
    /// replace its floating card. iOS 16.4–25: the system sheet with a clear background
    /// and this glass inside it. iOS 16.0–16.3: the system sheet unchanged (no clear sheet background).
    /// iPad in regular width (form sheets): glass, not inset.
    ///
    /// Lists and forms inside need `.scrollContentBackground(.hidden)` to show the glass.
    func liquidGlassSheetBackground(opaqueColor: Color = Color(uiColor: .systemBackground)) -> some View {
        modifier(LiquidGlassSheetModifier(opaqueColor: opaqueColor))
    }
}

// MARK: - Layout

/// The sheet glass's inset, roundness and opacity for how far the sheet is toward full height. Kept
/// pure so it can be unit tested.
public struct LiquidGlassSheetLayout: Equatable {
    /// Gap between the floating glass and the screen's sides and bottom.
    public static let floatingInset: CGFloat = 8
    public static let topCornerRadius: CGFloat = 28
    /// Smaller changes of `expansion` than this are ignored: each change redraws the sheet's glass.
    public static let expansionStep: CGFloat = 0.005
    /// The large detent's top sits about 10 pt below the safe area; anything within this counts as full.
    public static let fullHeightTopOffset: CGFloat = 20
    /// Over this last stretch of the drag toward full height the glass goes flush and opaque.
    public static let transitionDistance: CGFloat = 120

    /// 0 floating … 1 flush and opaque.
    public var expansion: CGFloat
    public var inset: CGFloat
    public var topCornerRadius: CGFloat
    public var bottomCornerRadius: CGFloat
    public var opaqueOpacity: Double

    /// - Parameters:
    ///   - screenCornerRadius: Roughly the display's corner radius (0 for square screens); the floating
    ///     glass's bottom corners follow it, inset.
    public init(expansion: CGFloat, screenCornerRadius: CGFloat, isRegularWidth: Bool) {
        let progress = min(max(expansion, 0), 1)
        self.expansion = progress
        if isRegularWidth {
            inset = 0
            topCornerRadius = Self.topCornerRadius
            bottomCornerRadius = Self.topCornerRadius
            opaqueOpacity = 0
            return
        }
        inset = Self.floatingInset * (1 - progress)
        topCornerRadius = Self.topCornerRadius
        // Concentric with the screen's corner while floating; square once flush (the screen rounds it).
        let floatingBottom = max(Self.topCornerRadius, screenCornerRadius - Self.floatingInset)
        bottomCornerRadius = floatingBottom * (1 - progress)
        opaqueOpacity = Double(progress)
    }

    /// How far toward full height a sheet whose top is at `sheetTop` (window coordinates) is.
    public static func expansion(sheetTop: CGFloat, windowSafeTop: CGFloat) -> CGFloat {
        let fullTop = windowSafeTop + fullHeightTopOffset
        let value = (fullTop + transitionDistance - sheetTop) / transitionDistance
        return min(max(value, 0), 1)
    }

    /// A guess at the display's corner radius: rounded screens have a home indicator (a bottom safe area).
    public static func screenCornerRadius(windowSafeBottom: CGFloat) -> CGFloat {
        windowSafeBottom > 0 ? 48 : 0
    }
}

/// A rectangle with one radius for the top corners and another for the bottom ones (iOS 16 has no
/// `UnevenRoundedRectangle`). Animatable, so the corners ease while the sheet moves.
struct LiquidGlassSheetShape: Shape {
    var topRadius: CGFloat
    var bottomRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topRadius, bottomRadius) }
        set {
            topRadius = newValue.first
            bottomRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let maxRadius = min(rect.width, rect.height) / 2
        let top = min(max(0, topRadius), maxRadius)
        let bottom = min(max(0, bottomRadius), maxRadius)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + top))
        path.addArc(center: CGPoint(x: rect.minX + top, y: rect.minY + top), radius: top,
                    startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX - top, y: rect.minY))
        path.addArc(center: CGPoint(x: rect.maxX - top, y: rect.minY + top), radius: top,
                    startAngle: .degrees(270), endAngle: .degrees(0), clockwise: false)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - bottom))
        path.addArc(center: CGPoint(x: rect.maxX - bottom, y: rect.maxY - bottom), radius: bottom,
                    startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        path.addLine(to: CGPoint(x: rect.minX + bottom, y: rect.maxY))
        path.addArc(center: CGPoint(x: rect.minX + bottom, y: rect.maxY - bottom), radius: bottom,
                    startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        path.closeSubpath()
        return path
    }
}

// MARK: - Modifier

private struct LiquidGlassSheetModifier: ViewModifier {
    let opaqueColor: Color

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var expansion: CGFloat = 0
    @State private var screenCornerRadius: CGFloat = 0

    private static var sheetGlass: LiquidGlass {
        var glass = LiquidGlass.regular
        glass.castsShadow = false
        return glass
    }

    /// iOS 26+: always the system sheet, even under `.liquidGlassRendering(.custom)`. Its sheet is
    /// itself a floating glass card that keeps its glass under `presentationBackground(.clear)`, so
    /// the custom glass could only be drawn inside it: a second card whose edges never lined up with
    /// the system's (seen in the demo's Custom mode on iOS 26).
    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
        } else {
            backport(content)
        }
        #else
        backport(content)
        #endif
    }

    @ViewBuilder
    private func backport(_ content: Content) -> some View {
        if #available(iOS 16.4, *) {
            glassSheet(content)
                .presentationBackground(.clear)
        } else {
            content
        }
    }

    private func glassSheet(_ content: Content) -> some View {
        let layout = LiquidGlassSheetLayout(
            expansion: expansion,
            screenCornerRadius: screenCornerRadius,
            isRegularWidth: horizontalSizeClass == .regular
        )
        let shape = LiquidGlassSheetShape(topRadius: layout.topCornerRadius, bottomRadius: layout.bottomCornerRadius)
        return content
            .padding(.horizontal, layout.inset)
            .background {
                Color.clear
                    // Its edges sit at the screen's: the shadow would never show, so none is drawn.
                    .liquidGlassEffect(Self.sheetGlass, in: shape)
                    .overlay(shape.fill(opaqueColor).opacity(layout.opaqueOpacity))
                    .padding(.horizontal, layout.inset)
                    .padding(.bottom, layout.inset)
                    .ignoresSafeArea(.container, edges: .bottom)
            }
            .background(
                LiquidGlassSheetTracker { sheetTop, safeInsets in
                    let newExpansion = LiquidGlassSheetLayout.expansion(sheetTop: sheetTop, windowSafeTop: safeInsets.top)
                    let newRadius = LiquidGlassSheetLayout.screenCornerRadius(windowSafeBottom: safeInsets.bottom)
                    if abs(newExpansion - expansion) > LiquidGlassSheetLayout.expansionStep {
                        // Eases a jump if the sheet only reports when a drag settles; follows the
                        // finger closely if it reports while dragging.
                        withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.86)) {
                            expansion = newExpansion
                        }
                    }
                    if newRadius != screenCornerRadius {
                        screenCornerRadius = newRadius
                    }
                }
                .ignoresSafeArea()
            )
    }
}

// MARK: - Tracker

/// Reports where the sheet's top is in its window whenever the sheet's size changes (a detent drag
/// resizes the sheet's content), plus the window's safe area.
private struct LiquidGlassSheetTracker: UIViewRepresentable {
    let onChange: (_ sheetTop: CGFloat, _ windowSafeInsets: UIEdgeInsets) -> Void

    func makeUIView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: TrackingView, context: Context) {
        uiView.onChange = onChange
    }

    final class TrackingView: UIView {
        var onChange: ((CGFloat, UIEdgeInsets) -> Void)?
        private var lastReported: (top: CGFloat, insets: UIEdgeInsets)?

        override func layoutSubviews() {
            super.layoutSubviews()
            report()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            report()
        }

        private func report() {
            guard let window else { return }
            let top = convert(bounds, to: nil).minY
            let insets = window.safeAreaInsets
            if let lastReported, abs(lastReported.top - top) < 0.5, lastReported.insets == insets { return }
            lastReported = (top, insets)
            // Layout can run inside a SwiftUI update; change state just after it.
            DispatchQueue.main.async { [weak self] in
                self?.onChange?(top, insets)
            }
        }
    }
}
