// TabBarSafeAreaApplier.swift — bottom safe area and minimize-on-scroll for LiquidGlassTabView below iOS 26.

import SwiftUI
import UIKit

// MARK: - Safe area for the bar

/// Adds the floating bar's height to the bottom safe area of every navigation stack in the tab layout,
/// pushed screens included, through UIKit's `additionalSafeAreaInsets` on each stack's navigation
/// controller.
///
/// It also watches the current tab's scrolling for minimize-on-scroll: scrolling down minimizes the bar,
/// scrolling up (or reaching the top) brings it back — by dragging or by a flick that coasts.
struct TabBarSafeAreaApplier: UIViewControllerRepresentable {
    let bottomInset: CGFloat
    /// Changes when the tab changes, so a tab's stack created on first visit gets the inset too.
    let refreshKey: AnyHashable
    let canMinimize: Bool
    let isMinimized: Bool
    let onMinimize: (Bool) -> Void

    func makeUIViewController(context: Context) -> ApplierController {
        ApplierController()
    }

    func updateUIViewController(_ controller: ApplierController, context: Context) {
        controller.bottomInset = bottomInset
        controller.canMinimize = canMinimize
        controller.isMinimized = isMinimized
        controller.onMinimize = onMinimize
        controller.applySoon()
    }

    final class ApplierController: UIViewController {
        var bottomInset: CGFloat = 0
        var canMinimize = false
        var isMinimized = false
        var onMinimize: ((Bool) -> Void)?

        /// The scroll view of the screen on show, whose drags decide when the bar minimizes.
        private weak var watchedScrollView: UIScrollView?
        /// The screen the watched scroll view was found on: the view tree is searched again only when
        /// the screen on show changes, not on every tick.
        private weak var watchedScreen: UIViewController?
        private var watchTimer: Timer?
        /// How far the finger has moved in one direction since the last direction change.
        private var dragTravel: CGFloat = 0
        private var lastTranslation: CGFloat = 0
        // Follows the content while a flick coasts after the finger lifts.
        private var offsetObservation: NSKeyValueObservation?
        private var lastOffset: CGFloat = 0

        override func viewDidLoad() {
            super.viewDidLoad()
            // Invisible and never in the way of touches; it only adjusts the stacks' insets.
            view.backgroundColor = .clear
            view.isUserInteractionEnabled = false
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            apply()
            startWatching()
            NotificationCenter.default.addObserver(
                self, selector: #selector(appDidEnterBackground),
                name: UIApplication.didEnterBackgroundNotification, object: nil
            )
            NotificationCenter.default.addObserver(
                self, selector: #selector(appWillEnterForeground),
                name: UIApplication.willEnterForegroundNotification, object: nil
            )
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            NotificationCenter.default.removeObserver(self)
            stopWatching()
        }

        /// Screens change on tab switches and pushes; a check twice a second follows them. It only
        /// compares which screen is on show; the view tree is searched only when that changed.
        private func startWatching() {
            watchTimer?.invalidate()
            let timer = Timer(timeInterval: 0.5, target: self, selector: #selector(updateWatchedScrollView),
                              userInfo: nil, repeats: true)
            timer.tolerance = 0.2
            RunLoop.main.add(timer, forMode: .default)
            watchTimer = timer
            updateWatchedScrollView()
        }

        private func stopWatching() {
            watchTimer?.invalidate()
            watchTimer = nil
            watchedScreen = nil
            watch(nil)
        }

        @objc private func appDidEnterBackground() { stopWatching() }

        @objc private func appWillEnterForeground() {
            guard view.window != nil else { return }
            startWatching()
        }

        /// After SwiftUI has added any new navigation controller, and once more in case it was late.
        func applySoon() {
            DispatchQueue.main.async { [weak self] in self?.apply() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in self?.apply() }
        }

        /// Only the navigation controllers next to this one (the tab stacks), never ones above the
        /// tab layout or in presented sheets.
        private func apply() {
            guard let container = parent else { return }
            // The system bar stays hidden, pushed screens included; the glass bar replaces it.
            for tabs in Self.controllers(of: UITabBarController.self, in: container) where !tabs.tabBar.isHidden {
                tabs.tabBar.isHidden = true
            }
            for navigation in Self.controllers(of: UINavigationController.self, in: container) {
                if navigation.additionalSafeAreaInsets.bottom != bottomInset {
                    navigation.additionalSafeAreaInsets.bottom = bottomInset
                }
            }
        }

        // MARK: Minimize on scroll

        /// Follows the main scroll view of the screen on show in the selected tab.
        @objc private func updateWatchedScrollView() {
            guard let container = parent else { return }
            let tabs = Self.controllers(of: UITabBarController.self, in: container).first
            guard let selected = tabs?.selectedViewController else { return }
            let navigation = selected as? UINavigationController
                ?? Self.controllers(of: UINavigationController.self, in: selected).first
            let screenController = navigation?.topViewController ?? selected
            // Same screen and its scroll view still on it: nothing to search.
            if screenController === watchedScreen, let watched = watchedScrollView, watched.window != nil {
                return
            }
            guard screenController.isViewLoaded else { return }
            let scrollView = Self.mainScrollView(in: screenController.view)
            // Remember the screen only once its scroll view is found (SwiftUI may add it a moment later).
            watchedScreen = scrollView == nil ? nil : screenController
            if scrollView !== watchedScrollView {
                watch(scrollView)
            }
        }

        private func watch(_ scrollView: UIScrollView?) {
            watchedScrollView?.panGestureRecognizer.removeTarget(self, action: #selector(handlePan(_:)))
            offsetObservation = nil
            watchedScrollView = scrollView
            guard let scrollView else { return }
            scrollView.panGestureRecognizer.addTarget(self, action: #selector(handlePan(_:)))
            lastOffset = scrollView.contentOffset.y
            offsetObservation = scrollView.observe(\.contentOffset) { [weak self] scrollView, _ in
                // UIKit changes contentOffset on the main thread.
                MainActor.assumeIsolated { self?.contentOffsetChanged(in: scrollView) }
            }
        }

        /// While a flick coasts, the content's movement counts like the finger's did, so a flick
        /// minimizes (or brings back) the bar just as a drag does.
        private func contentOffsetChanged(in scrollView: UIScrollView) {
            let offset = scrollView.contentOffset.y
            let delta = offset - lastOffset
            lastOffset = offset
            // Drags are handled by the pan; only coasting counts here.
            guard scrollView.isDecelerating, !scrollView.isTracking else { return }
            let top = -scrollView.adjustedContentInset.top
            if offset - top < Self.topZone {
                setMinimized(false)
                return
            }
            // The bounce at the bottom edge moves the content back up; that isn't a scroll up.
            let bottom = scrollView.contentSize.height + scrollView.adjustedContentInset.bottom
                - scrollView.bounds.height
            guard offset <= bottom else { return }
            travel(by: -delta)
        }

        /// Adds movement (negative = content scrolling down) and minimizes or restores the bar once
        /// it passes the threshold in one direction.
        private func travel(by delta: CGFloat) {
            // A change of direction starts counting again.
            dragTravel = (delta < 0) == (dragTravel < 0) ? dragTravel + delta : delta
            if dragTravel > Self.directionThreshold {
                setMinimized(false)
            } else if dragTravel < -Self.directionThreshold {
                setMinimized(true)
            }
        }

        /// Finger moving up (content scrolling down) minimizes; moving down brings the bar back.
        @objc private func handlePan(_ pan: UIPanGestureRecognizer) {
            guard let scrollView = watchedScrollView else { return }
            let translation = pan.translation(in: scrollView).y
            switch pan.state {
            case .began:
                lastTranslation = translation
                dragTravel = 0
            case .changed:
                let delta = translation - lastTranslation
                lastTranslation = translation
                let nearTop = scrollView.contentOffset.y + scrollView.adjustedContentInset.top < Self.topZone
                if nearTop {
                    setMinimized(false)
                } else {
                    travel(by: delta)
                }
            case .ended:
                // Keep the travel: a flick that coasts on adds to it (see contentOffsetChanged).
                break
            default:
                dragTravel = 0
            }
        }

        private func setMinimized(_ minimized: Bool) {
            guard minimized != isMinimized, canMinimize || !minimized else { return }
            isMinimized = minimized
            onMinimize?(minimized)
        }

        /// How far the finger moves one way before the bar reacts, so small wobbles don't toggle it.
        private static let directionThreshold: CGFloat = 24
        /// Near the top of the content the bar always stays full.
        private static let topZone: CGFloat = 40

        /// The outermost vertical scroll view that fills most of the screen (not a carousel or field).
        /// Breadth first, so the outermost one wins; a screen's main scroll view sits a few levels down,
        /// so the search stops at `maxDepth` instead of visiting every cell's views.
        static func mainScrollView(in root: UIView, maxDepth: Int = 16) -> UIScrollView? {
            var queue: [(view: UIView, depth: Int)] = [(root, 0)]
            var index = 0
            while index < queue.count {
                let (view, depth) = queue[index]
                index += 1
                if let scrollView = view as? UIScrollView, !(view is UITextView),
                   scrollView.bounds.width >= root.bounds.width * 0.8,
                   scrollView.bounds.height >= root.bounds.height * 0.5 {
                    return scrollView
                }
                // A scroll view that isn't the main one (a carousel): its content is never the screen's.
                guard depth < maxDepth, !(view is UIScrollView) else { continue }
                for child in view.subviews where !child.isHidden {
                    queue.append((child, depth + 1))
                }
            }
            return nil
        }

        /// The first controllers of a kind below `controller` (not those nested inside a match).
        private static func controllers<T: UIViewController>(of type: T.Type, in controller: UIViewController) -> [T] {
            controller.children.flatMap { child -> [T] in
                if let match = child as? T {
                    return [match]
                }
                return controllers(of: type, in: child)
            }
        }
    }
}
