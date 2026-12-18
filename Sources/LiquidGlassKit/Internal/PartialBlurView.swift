// PartialBlurView.swift — a UIVisualEffectView stopped part-way through its blur, public API only.

import SwiftUI
import UIKit

/// A system material applied at a fraction of its strength.
///
/// A paused `UIViewPropertyAnimator` holds the effect between "none" and the full material, so the
/// blur (and the material's colour boost) can be as light as liquid glass needs. iOS can finish paused
/// animators when the app goes to the background, so the effect is set up again on return.
struct PartialBlurView: UIViewRepresentable {
    var style: UIBlurEffect.Style
    var intensity: CGFloat
    /// Rounds the blur itself to the glass's outline (capsule, circle, rounded rectangle), so no SwiftUI
    /// clip (a mask: an extra drawing pass every frame) is needed. `.other`: not rounded.
    var outline: GlassShapeKind = .other

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> GlassBlurContainer {
        let view = GlassBlurContainer()
        view.isUserInteractionEnabled = false
        view.outline = outline
        context.coordinator.attach(to: view.effectView)
        context.coordinator.configure(style: style, intensity: intensity, force: true)
        return view
    }

    func updateUIView(_ uiView: GlassBlurContainer, context: Context) {
        uiView.outline = outline
        context.coordinator.configure(style: style, intensity: intensity, force: false)
    }

    /// The blur, with its corners matching `outline` through any resize. UIKit rounds a visual effect
    /// view's backdrop itself, which costs far less than a mask. A sheet's two radii: the blur rounds
    /// the top corners and this container the bottom ones.
    final class GlassBlurContainer: UIView {
        let effectView = UIVisualEffectView(effect: nil)

        var outline: GlassShapeKind = .other {
            didSet { if outline != oldValue { setNeedsLayout() } }
        }

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear
            effectView.isUserInteractionEnabled = false
            effectView.frame = bounds
            effectView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(effectView)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            let half = max(0, min(bounds.width, bounds.height) / 2)
            switch outline {
            case .sheet(let top, let bottom):
                let topRadius = min(max(0, top), half)
                let bottomRadius = min(max(0, bottom), half)
                Self.round(effectView, radius: topRadius, corners: [.layerMinXMinYCorner, .layerMaxXMinYCorner],
                           curve: .circular)
                Self.round(self, radius: bottomRadius, corners: [.layerMinXMaxYCorner, .layerMaxXMaxYCorner],
                           curve: .circular)
            case .other:
                Self.round(effectView, radius: 0, corners: Self.allCorners, curve: .circular)
                Self.round(self, radius: 0, corners: Self.allCorners, curve: .circular)
            default:
                Self.round(effectView, radius: outline.cornerRadius(for: bounds.size), corners: Self.allCorners,
                           curve: outline.usesContinuousCorners ? .continuous : .circular)
                Self.round(self, radius: 0, corners: Self.allCorners, curve: .circular)
            }
        }

        private static let allCorners: CACornerMask = [
            .layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner
        ]

        /// Sets only what changed (layout runs every frame while glass resizes).
        private static func round(_ view: UIView, radius: CGFloat, corners: CACornerMask, curve: CALayerCornerCurve) {
            let layer = view.layer
            if layer.cornerRadius != radius { layer.cornerRadius = radius }
            if layer.maskedCorners != corners { layer.maskedCorners = corners }
            if layer.cornerCurve != curve { layer.cornerCurve = curve }
            let clips = radius > 0
            if view.clipsToBounds != clips { view.clipsToBounds = clips }
        }
    }

    static func dismantleUIView(_ uiView: GlassBlurContainer, coordinator: Coordinator) {
        coordinator.tearDown()
    }

    @MainActor
    final class Coordinator: NSObject {
        private weak var view: UIVisualEffectView?
        private var animator: UIViewPropertyAnimator?
        private var style: UIBlurEffect.Style = .systemUltraThinMaterial
        private var intensity: CGFloat = -1

        func attach(to view: UIVisualEffectView) {
            self.view = view
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(reapply),
                name: UIApplication.willEnterForegroundNotification,
                object: nil
            )
        }

        func configure(style: UIBlurEffect.Style, intensity: CGFloat, force: Bool) {
            let clamped = min(max(intensity, 0), 1)
            guard force || style != self.style || clamped != self.intensity else { return }
            self.style = style
            self.intensity = clamped
            guard let view else { return }

            stopAnimator()
            view.effect = nil
            let effect = UIBlurEffect(style: style)
            if clamped >= 1 {
                view.effect = effect
                return
            }
            guard clamped > 0 else { return }
            let animator = UIViewPropertyAnimator(duration: 1, curve: .linear) { [weak view] in
                view?.effect = effect
            }
            animator.pausesOnCompletion = true
            animator.fractionComplete = clamped
            self.animator = animator
        }

        func tearDown() {
            NotificationCenter.default.removeObserver(self)
            stopAnimator()
        }

        @objc private func reapply() {
            configure(style: style, intensity: intensity, force: true)
        }

        private func stopAnimator() {
            guard let animator else { return }
            if animator.state == .active {
                animator.stopAnimation(true)
            }
            if animator.state == .stopped {
                animator.finishAnimation(at: .current)
            }
            self.animator = nil
        }
    }
}
