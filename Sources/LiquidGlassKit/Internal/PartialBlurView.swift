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
    /// Rounds the blur itself into a capsule (or circle). SwiftUI's `clipShape` doesn't reach a UIKit
    /// view everywhere: in a navigation bar button on iOS 16–18 the blur showed as a square.
    var isCapsule = false

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIVisualEffectView {
        let view = CapsuleBlurView(effect: nil)
        view.isUserInteractionEnabled = false
        view.isCapsule = isCapsule
        context.coordinator.attach(to: view)
        context.coordinator.configure(style: style, intensity: intensity, force: true)
        return view
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        (uiView as? CapsuleBlurView)?.isCapsule = isCapsule
        context.coordinator.configure(style: style, intensity: intensity, force: false)
    }

    /// Keeps its corner radius at half its short side when `isCapsule`, through any resize.
    final class CapsuleBlurView: UIVisualEffectView {
        var isCapsule = false {
            didSet { if isCapsule != oldValue { setNeedsLayout() } }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            layer.cornerRadius = isCapsule ? min(bounds.width, bounds.height) / 2 : 0
            layer.cornerCurve = .circular
            clipsToBounds = isCapsule
        }
    }

    static func dismantleUIView(_ uiView: UIVisualEffectView, coordinator: Coordinator) {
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
