// LiquidGlassSlider.swift — iOS 26's slider, whose knob turns into a lens while dragged, for iOS 16+.

import SwiftUI
import UIKit

/// iOS 26's slider.
///
/// ```swift
/// LiquidGlassSlider(value: $hours, in: 0...8, step: 0.5)
///     .tint(.orange)
/// ```
///
/// iOS 26+: the system `Slider`. Below it: a thin track filled with the tint up to a capsule knob.
/// Pressing turns the knob into a clear lens; dragging anywhere on the slider moves the value by the
/// finger's movement (not to the finger), like the system slider.
public struct LiquidGlassSlider: View {
    @Binding private var value: Double
    private let bounds: ClosedRange<Double>
    private let step: Double?

    @Environment(\.liquidGlassRendering) private var rendering

    public init(value: Binding<Double>, in bounds: ClosedRange<Double> = 0...1, step: Double? = nil) {
        self._value = value
        self.bounds = bounds
        self.step = step
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            if let step {
                Slider(value: $value, in: bounds, step: step)
            } else {
                Slider(value: $value, in: bounds)
            }
        } else {
            CustomSlider(value: $value, bounds: bounds, step: step)
        }
        #else
        CustomSlider(value: $value, bounds: bounds, step: step)
        #endif
    }
}

/// The slider's sizes and value maths. Pure, so it can be unit tested.
public struct LiquidGlassSliderLayout: Equatable {
    public static let height: CGFloat = 28
    public static let trackHeight: CGFloat = 6
    public static let knobSize = CGSize(width: 38, height: 24)
    public static let lensScale: CGFloat = 1.45

    public let width: CGFloat

    public init(width: CGFloat) {
        self.width = width
    }

    /// How far the knob's centre can travel (the knob stays inside the slider).
    public var travel: CGFloat { max(0, width - Self.knobSize.width) }

    /// The knob's centre for a value.
    public func knobCenter(for value: Double, in bounds: ClosedRange<Double>) -> CGFloat {
        Self.knobSize.width / 2 + travel * CGFloat(Self.fraction(of: value, in: bounds))
    }

    /// The value after a drag that started at `startValue` and moved `translation` points, clamped and
    /// snapped to `step`.
    public func value(
        startingAt startValue: Double, translation: CGFloat, in bounds: ClosedRange<Double>, step: Double?
    ) -> Double {
        guard travel > 0 else { return startValue }
        let span = bounds.upperBound - bounds.lowerBound
        let raw = startValue + Double(translation / travel) * span
        return Self.snapped(raw, in: bounds, step: step)
    }

    /// `value` clamped to `bounds` and rounded to the nearest `step` from the lower bound.
    public static func snapped(_ value: Double, in bounds: ClosedRange<Double>, step: Double?) -> Double {
        var result = min(max(value, bounds.lowerBound), bounds.upperBound)
        if let step, step > 0 {
            result = bounds.lowerBound + ((result - bounds.lowerBound) / step).rounded() * step
            result = min(max(result, bounds.lowerBound), bounds.upperBound)
        }
        return result
    }

    static func fraction(of value: Double, in bounds: ClosedRange<Double>) -> Double {
        let span = bounds.upperBound - bounds.lowerBound
        guard span > 0 else { return 0 }
        return min(max((value - bounds.lowerBound) / span, 0), 1)
    }
}

private struct CustomSlider: View {
    @Binding var value: Double
    let bounds: ClosedRange<Double>
    let step: Double?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    @State private var width: CGFloat = 0
    @State private var isPressing = false
    /// The value when the drag began.
    @State private var startValue: Double?

    private typealias Layout = LiquidGlassSliderLayout

    private var layout: Layout { Layout(width: width) }
    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        let center = layout.knobCenter(for: value, in: bounds)
        ZStack(alignment: .leading) {
            Capsule()
                .fill(Color(uiColor: .systemFill))
                .frame(height: Layout.trackHeight)
            Capsule()
                .fill(.tint)
                .frame(width: max(Layout.trackHeight, center), height: Layout.trackHeight)
            knob(center: center)
        }
        .frame(height: Layout.height)
        .frame(maxWidth: .infinity)
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { width = $0 }
            }
        )
        .contentShape(Rectangle())
        .gesture(gesture, including: isEnabled ? .all : .none)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityElement()
        .accessibilityValue(Text(value, format: .number.precision(.fractionLength(0...2))))
        .accessibilityAdjustableAction { direction in
            let amount = step ?? (bounds.upperBound - bounds.lowerBound) / 10
            switch direction {
            case .increment: value = Layout.snapped(value + amount, in: bounds, step: step)
            case .decrement: value = Layout.snapped(value - amount, in: bounds, step: step)
            @unknown default: break
            }
        }
    }

    private func knob(center: CGFloat) -> some View {
        ZStack {
            LensThumb(isDark: isDark)
                .opacity(isPressing ? 0 : 1)
            LensGlass(isDark: isDark)
                .opacity(isPressing ? 1 : 0)
        }
        .frame(width: Layout.knobSize.width, height: Layout.knobSize.height)
        .scaleEffect(isPressing ? Layout.lensScale : 1)
        .offset(x: center - Layout.knobSize.width / 2)
        .allowsHitTesting(false)
    }

    private var gesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { drag in
                if startValue == nil {
                    startValue = value
                    withAnimation(GlassMotion.lensPress) { isPressing = true }
                }
                let newValue = layout.value(
                    startingAt: startValue ?? value, translation: drag.translation.width, in: bounds, step: step
                )
                guard newValue != value else { return }
                if step != nil {
                    UISelectionFeedbackGenerator().selectionChanged()
                }
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { value = newValue }
            }
            .onEnded { _ in
                startValue = nil
                withAnimation(GlassMotion.lensRelease) { isPressing = false }
            }
    }
}
