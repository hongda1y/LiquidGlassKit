// LiquidGlassToggle.swift — iOS 26's switch, whose knob turns into a lens, for iOS 16+.

import SwiftUI
import UIKit

public extension View {
    /// iOS 26's switch: the system switch on iOS 26 and later; `LiquidGlassToggleStyle` below it.
    ///
    /// - Parameter onColor: The track's colour when on (`nil`: green, like the system switch).
    func liquidGlassToggleStyle(onColor: Color? = nil) -> some View {
        modifier(LiquidGlassToggleStyleModifier(onColor: onColor))
    }
}

/// iOS 26's switch on every iOS version: a wide track and a capsule knob. Pressing turns the knob into
/// a clear lens a little bigger than the track; dragging slides it, and letting go settles it on or
/// off (a tap just toggles).
public struct LiquidGlassToggleStyle: ToggleStyle {
    public var onColor: Color?

    public init(onColor: Color? = nil) {
        self.onColor = onColor
    }

    public func makeBody(configuration: Configuration) -> some View {
        ToggleRowLayout {
            configuration.label
            LiquidGlassSwitch(isOn: configuration.$isOn, onColor: onColor ?? Color(uiColor: .systemGreen))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(Text(configuration.isOn ? "On" : "Off"))
        .accessibilityAction { configuration.isOn.toggle() }
    }
}

/// The label on the leading side and the switch on the trailing side across the full width, like the
/// system switch. With a hidden or empty label (no width) it is only as wide
/// as the switch, as the system switch is: filling the width there made rows share their space with it,
/// so a title beside it got about a third of the row and wrapped.
private struct ToggleRowLayout: Layout {
    /// The gap between the label and the switch.
    static let spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let switchSize = subviews[1].sizeThatFits(.unspecified)
        guard !Self.isHidden(subviews[0]) else { return switchSize }
        let labelWidth = (proposal.width ?? .infinity) - switchSize.width - Self.spacing
        let label = subviews[0].sizeThatFits(ProposedViewSize(width: max(0, labelWidth), height: proposal.height))
        let width = proposal.width ?? (label.width + Self.spacing + switchSize.width)
        return CGSize(width: width, height: max(label.height, switchSize.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let switchSize = subviews[1].sizeThatFits(.unspecified)
        subviews[1].place(
            at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: ProposedViewSize(switchSize)
        )
        let labelWidth = max(0, bounds.width - switchSize.width - Self.spacing)
        subviews[0].place(
            at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading,
            proposal: ProposedViewSize(width: labelWidth, height: bounds.height)
        )
    }

    /// Hidden or empty (`Toggle("", …)`): no width, though an empty text can still be a line tall.
    private static func isHidden(_ label: LayoutSubview) -> Bool {
        label.sizeThatFits(.unspecified).width < 1
    }
}

private struct LiquidGlassToggleStyleModifier: ViewModifier {
    let onColor: Color?

    @Environment(\.liquidGlassRendering) private var rendering

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            if let onColor {
                content.toggleStyle(.switch).tint(onColor)
            } else {
                content.toggleStyle(.switch)
            }
        } else {
            content.toggleStyle(LiquidGlassToggleStyle(onColor: onColor))
        }
        #else
        content.toggleStyle(LiquidGlassToggleStyle(onColor: onColor))
        #endif
    }
}

/// The switch's sizes, and where the knob sits for a drag. Pure, so it can be unit tested.
public struct LiquidGlassSwitchLayout: Equatable {
    public static let trackSize = CGSize(width: 64, height: 28)
    public static let knobSize = CGSize(width: 38, height: 24)
    public static let inset: CGFloat = 2
    /// The lens is a little bigger than the track, like iOS 26.
    public static let lensScale: CGFloat = 1.45

    /// The knob's centre when off and when on.
    public static var offCenter: CGFloat { inset + knobSize.width / 2 }
    public static var onCenter: CGFloat { trackSize.width - inset - knobSize.width / 2 }

    /// 0 off … 1 on, for a knob centre (clamped to the track).
    public static func progress(forKnobCenter center: CGFloat) -> CGFloat {
        let value = (center - offCenter) / (onCenter - offCenter)
        return min(max(value, 0), 1)
    }

    /// The knob centre for a drag that started with the switch `isOn` and moved `translation`.
    public static func knobCenter(startingOn isOn: Bool, translation: CGFloat) -> CGFloat {
        let start = isOn ? onCenter : offCenter
        return min(max(start + translation, offCenter), onCenter)
    }
}

private struct LiquidGlassSwitch: View {
    @Binding var isOn: Bool
    let onColor: Color

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    @State private var isPressing = false
    /// The knob's centre while dragging; `nil` when it sits at off or on.
    @State private var dragCenter: CGFloat?
    @State private var didDrag = false

    private typealias Layout = LiquidGlassSwitchLayout

    private var knobCenter: CGFloat { dragCenter ?? (isOn ? Layout.onCenter : Layout.offCenter) }
    private var progress: CGFloat { Layout.progress(forKnobCenter: knobCenter) }
    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color(uiColor: .systemFill))
            Capsule().fill(onColor).opacity(Double(progress))
            knob
        }
        .frame(width: Layout.trackSize.width, height: Layout.trackSize.height)
        .contentShape(Capsule())
        .gesture(gesture, including: isEnabled ? .all : .none)
        .opacity(isEnabled ? 1 : 0.5)
    }

    /// A solid knob at rest; a clear lens, a little bigger than the track, while pressed.
    private var knob: some View {
        ZStack {
            LensThumb(isDark: isDark)
                .opacity(isPressing ? 0 : 1)
            LensGlass(isDark: isDark)
                .opacity(isPressing ? 1 : 0)
        }
        .frame(width: Layout.knobSize.width, height: Layout.knobSize.height)
        .scaleEffect(isPressing ? Layout.lensScale : 1)
        .offset(x: knobCenter - Layout.knobSize.width / 2)
        .allowsHitTesting(false)
    }

    private var gesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isPressing {
                    withAnimation(GlassMotion.lensPress) { isPressing = true }
                }
                guard didDrag || abs(value.translation.width) > 4 else { return }
                didDrag = true
                let center = Layout.knobCenter(startingOn: isOn, translation: value.translation.width)
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { dragCenter = center }
            }
            .onEnded { _ in
                let newValue = didDrag ? progress > 0.5 : !isOn
                if newValue != isOn {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
                withAnimation(GlassMotion.lensRelease) {
                    isOn = newValue
                    isPressing = false
                    dragCenter = nil
                }
                didDrag = false
            }
    }
}
