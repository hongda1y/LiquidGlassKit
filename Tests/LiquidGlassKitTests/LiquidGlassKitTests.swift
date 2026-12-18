// LiquidGlassKitTests.swift — the glass description and the values the custom renderer draws with.

import SwiftUI
import Testing
import UIKit
@testable import LiquidGlassKit

@Suite("LiquidGlass")
struct LiquidGlassTests {
    @Test func builderSetsTintAndInteraction() {
        let glass = LiquidGlass.regular.tint(.red).interactive()
        #expect(glass.variant == .regular)
        #expect(glass.tintColor == .red)
        #expect(glass.isInteractive)
    }

    @Test func builderLeavesOriginalUnchanged() {
        let original = LiquidGlass.clear
        _ = original.tint(.blue).interactive()
        #expect(original.tintColor == nil)
        #expect(original.isInteractive == false)
    }

    @Test func tintNilRemovesTint() {
        #expect(LiquidGlass.regular.tint(.red).tint(nil).tintColor == nil)
    }
}

@Suite("GlassAppearance")
struct GlassAppearanceTests {
    @Test func identityDrawsNothing() {
        let appearance = GlassAppearance.resolve(for: .identity, colorScheme: .light)
        #expect(appearance.isVisible == false)
        #expect(appearance.shadowOpacity == 0)
    }

    @Test func clearIsLessBlurredThanRegular() {
        for scheme in [ColorScheme.light, .dark] {
            let regular = GlassAppearance.resolve(for: .regular, colorScheme: scheme)
            let clear = GlassAppearance.resolve(for: .clear, colorScheme: scheme)
            #expect(clear.blurIntensity < regular.blurIntensity)
            #expect(clear.fillOpacity < regular.fillOpacity)
        }
    }

    @Test func darkFillIsDarkAndRimIsSofter() {
        let light = GlassAppearance.resolve(for: .regular, colorScheme: .light)
        let dark = GlassAppearance.resolve(for: .regular, colorScheme: .dark)
        #expect(dark.fillWhite < light.fillWhite)
        #expect(dark.rimOpacity < light.rimOpacity)
    }

    @Test func tintOnlyWhenTinted() {
        #expect(GlassAppearance.resolve(for: .regular, colorScheme: .light).tintOpacity == 0)
        #expect(GlassAppearance.resolve(for: .regular.tint(.red), colorScheme: .light).tintOpacity > 0)
    }

    @Test func tintIsStrongAndNotWashedOutByWhiteFill() {
        let plain = GlassAppearance.resolve(for: .regular, colorScheme: .light)
        let tinted = GlassAppearance.resolve(for: .regular.tint(.blue), colorScheme: .light)
        #expect(tinted.tintOpacity >= 0.85)
        #expect(tinted.fillOpacity < plain.fillOpacity)
        #expect(tinted.edgeGlowOpacity < plain.edgeGlowOpacity)
    }

    @Test func increasedContrastStrengthensRimWithinBounds() {
        let normal = GlassAppearance.resolve(for: .regular, colorScheme: .light)
        let strong = GlassAppearance.resolve(for: .regular, colorScheme: .light, increasedContrast: true)
        #expect(strong.rimOpacity > normal.rimOpacity)
        #expect(strong.rimOpacity <= 1)
        #expect(strong.rimWidth > normal.rimWidth)
    }

    @Test func reduceTransparencyUsesSolidFallback() {
        let appearance = GlassAppearance.resolve(for: .regular, colorScheme: .light, reduceTransparency: true)
        #expect(appearance.usesSolidFallback)
        #expect(appearance.blurIntensity == 0)
    }

    @Test func unitPointIsClampedAndCentredForEmptySize() {
        let size = CGSize(width: 200, height: 100)
        #expect(GlassAppearance.unitPoint(for: CGPoint(x: 50, y: 50), in: size) == UnitPoint(x: 0.25, y: 0.5))
        #expect(GlassAppearance.unitPoint(for: CGPoint(x: -20, y: 300), in: size) == UnitPoint(x: 0, y: 1))
        #expect(GlassAppearance.unitPoint(for: .zero, in: .zero) == .center)
    }

    @Test func edgeBandNeverExceedsAThirdOfShortSide() {
        #expect(GlassAppearance.edgeBand(for: CGSize(width: 300, height: 200), preferred: 20) == 20)
        #expect(GlassAppearance.edgeBand(for: CGSize(width: 44, height: 30), preferred: 20) == 10)
        #expect(GlassAppearance.edgeBand(for: .zero, preferred: 20) == 0)
    }
}

@Suite("Press and stretch")
struct GlassStretchTests {
    @Test func pressedScaleIsSmallerForWideGlass() {
        let button = GlassAppearance.pressedScale(for: CGSize(width: 56, height: 56))
        let tabBar = GlassAppearance.pressedScale(for: CGSize(width: 280, height: 60))
        #expect(abs(button - (1 + 16.0 / 56)) < 0.0001)
        #expect(tabBar < button)
        #expect(tabBar > 1)
        #expect(GlassAppearance.pressedScale(for: .zero) == 1)
    }

    @Test func noDragMeansNoStretch() {
        #expect(GlassStretch.forDrag(.zero, glassSize: CGSize(width: 56, height: 56)) == .none)
        #expect(GlassStretch.forDrag(CGSize(width: 30, height: 0), glassSize: .zero) == .none)
    }

    @Test func dragPullsTowardFingerWithinLimit() {
        let stretch = GlassStretch.forDrag(CGSize(width: 500, height: 0), glassSize: CGSize(width: 56, height: 56))
        #expect(stretch.offset.width > 0)
        #expect(stretch.offset.width < 56 * 0.25 / 2)
        #expect(stretch.offset.height == 0)
        #expect(stretch.scaleX > 1)
        #expect(stretch.scaleY < 1)
    }

    @Test func dragLeftMovesLeft() {
        let stretch = GlassStretch.forDrag(CGSize(width: -20, height: 0), glassSize: CGSize(width: 56, height: 56))
        #expect(stretch.offset.width < 0)
    }

    @Test func rubberBandSlowsDown() {
        let near = GlassStretch.rubberBand(8, limit: 8)
        let far = GlassStretch.rubberBand(80, limit: 8)
        #expect(far > near)
        #expect(far - near < 80 - 8)
        #expect(far < 8)
    }
}

@Suite("LiquidGlassTabBarLayout")
struct LiquidGlassTabBarLayoutTests {
    // 4 tabs in a 328 pt bar: 4 pt inset each side leaves 320 pt, 80 pt per tab.
    let layout = LiquidGlassTabBarLayout(width: 328, count: 4)

    @Test func splitsWidthEvenlyInsideInset() {
        #expect(layout.itemWidth == 80)
        #expect(layout.center(of: 0) == 44)
        #expect(layout.center(of: 3) == 284)
    }

    @Test func findsTabUnderFingerAndClampsToEnds() {
        #expect(layout.index(at: 50) == 0)
        #expect(layout.index(at: 130) == 1)
        #expect(layout.index(at: -40) == 0)
        #expect(layout.index(at: 900) == 3)
    }

    @Test func lensCentreStaysInsideBar() {
        #expect(layout.clampedCenter(0) == 44)
        #expect(layout.clampedCenter(500) == 284)
        #expect(layout.clampedCenter(150) == 150)
    }

    @Test func emptyBarIsSafe() {
        let empty = LiquidGlassTabBarLayout(width: 0, count: 0)
        #expect(empty.itemWidth == 0)
        #expect(empty.index(at: 10) == 0)
    }
}

@Suite("LiquidGlassButton")
struct LiquidGlassButtonTests {
    @Test func layoutGrowsWithControlSize() {
        let sizes: [ControlSize] = [.mini, .small, .regular, .large]
        let heights = sizes.map { LiquidGlassButtonLayout(controlSize: $0).minHeight }
        #expect(heights == heights.sorted())
        #expect(Set(heights).count == heights.count)
    }

    @Test func regularButtonIsComfortablyTappable() {
        // Regular and large buttons on their own; smaller sizes are meant for dense rows.
        #expect(LiquidGlassButtonLayout(controlSize: .regular).minHeight >= 36)
        #expect(LiquidGlassButtonLayout(controlSize: .large).minHeight >= 44)
    }

    @Test func environmentTintCountsAsTinted() {
        var glass = LiquidGlass.regular
        #expect(glass.isTinted == false)
        glass.usesEnvironmentTint = true
        #expect(glass.isTinted)
        let tinted = GlassAppearance.resolve(for: glass, colorScheme: .light)
        let colored = GlassAppearance.resolve(for: .regular.tint(.blue), colorScheme: .light)
        #expect(tinted == colored)
    }

    @Test func shapeKinds() {
        #expect(LiquidGlassButtonShape.circle.isCircle)
        #expect(LiquidGlassButtonShape.capsule.isCircle == false)
        #expect(LiquidGlassButtonShape.roundedRectangle(cornerRadius: 12) != .roundedRectangle(cornerRadius: 8))
    }
}

@Suite("GlassField")
struct GlassFieldTests {
    @Test func gapIsZeroWhenTouchingOrOverlapping() {
        let first = CGRect(x: 0, y: 0, width: 50, height: 50)
        #expect(GlassField.gap(first, CGRect(x: 50, y: 0, width: 50, height: 50)) == 0)
        #expect(GlassField.gap(first, CGRect(x: 20, y: 20, width: 50, height: 50)) == 0)
    }

    @Test func gapIsEdgeDistance() {
        let first = CGRect(x: 0, y: 0, width: 50, height: 50)
        #expect(GlassField.gap(first, CGRect(x: 70, y: 0, width: 50, height: 50)) == 20)
        // Diagonal: 30 across, 40 down.
        #expect(GlassField.gap(first, CGRect(x: 80, y: 90, width: 10, height: 10)) == 50)
    }

    @Test func clustersJoinThroughNeighbours() {
        let rects = [
            CGRect(x: 0, y: 0, width: 40, height: 40),
            CGRect(x: 50, y: 0, width: 40, height: 40),     // 10 from the first
            CGRect(x: 100, y: 0, width: 40, height: 40),    // 10 from the second
            CGRect(x: 300, y: 0, width: 40, height: 40)     // far away
        ]
        #expect(GlassField.clusters(rects, spacing: 12) == [[0, 1, 2], [3]])
        #expect(GlassField.clusters(rects, spacing: 5) == [[0], [1], [2], [3]])
    }

    @Test func blurGrowsWithSpacingButNeverVanishes() {
        #expect(GlassField.blurRadius(forSpacing: 0) == 3)
        #expect(GlassField.blurRadius(forSpacing: 27) == 20)
    }

    @Test func levelRisesInsideTheEdge() {
        #expect(GlassField.level(atDepth: 0, sigma: 10) == 0.5)
        let shallow = GlassField.level(atDepth: 2, sigma: 10)
        let deep = GlassField.level(atDepth: 10, sigma: 10)
        #expect(shallow > 0.5 && shallow < deep)
        // One σ in: Φ(1) ≈ 0.841.
        #expect(abs(deep - 0.841) < 0.001)
        #expect(GlassField.level(atDepth: 1000, sigma: 10) < 1)
    }
}

@Suite("GlassSlots")
struct GlassSlotTests {
    private let namespace = Namespace().wrappedValue

    private func item(_ frame: CGRect, id: String? = nil,
                      transition: LiquidGlassEffectTransition = .matchedGeometry) -> ResolvedGlassItem {
        ResolvedGlassItem(
            frame: frame, shape: AnyShape(Circle()), glass: .regular,
            appearance: GlassAppearance.resolve(for: .regular, colorScheme: .light),
            union: nil, glassID: id.map { LiquidGlassUnionKey(id: AnyHashable($0), namespace: namespace) },
            transition: transition, scaleX: 1, scaleY: 1, offset: .zero, touchPoint: .center,
            isPressed: false, pressAmount: 0
        )
    }

    private let plus = CGRect(x: 0, y: 0, width: 44, height: 44)
    private let camera = CGRect(x: 60, y: 0, width: 44, height: 44)

    @Test func newGlassWithIDGrowsOutOfTheNearestGlass() {
        let store = GlassSlotStore()
        store.update(with: [item(plus, id: "plus")])
        store.update(with: [item(plus, id: "plus"), item(camera, id: "camera")])
        #expect(store.slots.count == 2)
        #expect(store.slots[1].anchor == plus)
    }

    @Test func newGlassWithoutIDMaterializesAtItsCentre() {
        let store = GlassSlotStore()
        store.update(with: [item(plus, id: "plus")])
        store.update(with: [item(plus, id: "plus"), item(camera)])
        #expect(store.slots[1].anchor == CGRect(x: camera.midX, y: camera.midY, width: 0, height: 0))
    }

    @Test func removedGlassFlowsIntoTheNearestGlassAndComesBack() {
        let store = GlassSlotStore()
        store.update(with: [item(plus, id: "plus"), item(camera, id: "camera")])
        store.update(with: [item(plus, id: "plus")])
        #expect(store.slots[1].removedTarget == plus)
        store.update(with: [item(plus, id: "plus"), item(camera, id: "camera")])
        #expect(store.slots.count == 2)
        #expect(store.slots[1].isPresent)
    }

    @Test func updatingTwiceWithTheSameGlassChangesNothing() {
        let store = GlassSlotStore()
        let items = [item(plus, id: "plus"), item(camera, id: "camera")]
        store.update(with: items)
        store.update(with: items)
        #expect(store.slots.count == 2)
        #expect(store.layoutVersion == 0)
    }

    @Test func unseenSlotDecodesToItsAnchorNotPresent() {
        let store = GlassSlotStore()
        store.update(with: [item(plus, id: "plus")])
        let before = GlassItemVector(slots: store.slots, layoutVersion: store.layoutVersion)
        store.update(with: [item(plus, id: "plus"), item(camera, id: "camera")])
        let after = GlassItemVector(slots: store.slots, layoutVersion: store.layoutVersion)
        // The animation's start: the old values, with the new slot counted as zeros.
        var start = after
        start.scale(by: 0)
        start = start + before
        let items = start.items(for: store.slots, layoutVersion: store.layoutVersion)
        #expect(items.count == 1)   // the new glass isn't there yet
        // Halfway, it's half there, between the + button and its place.
        var halfway = after - before
        halfway.scale(by: 0.5)
        halfway = before + halfway
        let middle = halfway.items(for: store.slots, layoutVersion: store.layoutVersion)
        #expect(middle.count == 2)
        #expect(abs(middle[1].presence - 0.5) < 0.001)
        #expect(abs(middle[1].frame.minX - 30) < 0.001)
    }

    @Test func droppingRemovedSlotsBumpsTheLayout() {
        let store = GlassSlotStore()
        let many = (0...GlassSlotStore.maxRemovedSlots).map {
            item(CGRect(x: CGFloat($0) * 50, y: 0, width: 44, height: 44), id: "item\($0)")
        }
        store.update(with: [item(plus, id: "plus")] + many)
        store.update(with: [item(plus, id: "plus")])
        #expect(store.slots.count == 1)
        #expect(store.layoutVersion == 1)
    }
}

@Suite("LiquidGlassMenuLayout")
struct LiquidGlassMenuLayoutTests {
    private let screen = CGRect(x: 0, y: 0, width: 393, height: 852)
    private let insets = UIEdgeInsets(top: 59, left: 0, bottom: 34, right: 0)

    @Test func buttonNearTheTopOpensDownwardCoveringIt() {
        let button = CGRect(x: 20, y: 70, width: 44, height: 44)
        let layout = LiquidGlassMenuLayout(labelFrame: button, bounds: screen, safeInsets: insets)
        #expect(layout.opensDownward)
        #expect(layout.region.minY == button.minY)
        #expect(layout.region.minX == button.minX)
        #expect(layout.region.width == LiquidGlassMenuLayout.preferredWidth)
    }

    @Test func buttonNearTheBottomOpensUpward() {
        let button = CGRect(x: 20, y: 760, width: 44, height: 44)
        let layout = LiquidGlassMenuLayout(labelFrame: button, bounds: screen, safeInsets: insets)
        #expect(layout.opensDownward == false)
        #expect(layout.region.maxY == button.maxY)
        #expect(layout.growAnchor(for: button).y == 1)
    }

    /// Measured on iOS 26: a button 60 % down an iPhone 17 Pro screen opens its menu upward, although
    /// a 4-row menu would fit below.
    @Test func buttonBelowTheMiddleOpensTowardTheRoomierSide() {
        let phone = CGRect(x: 0, y: 0, width: 402, height: 874)
        let phoneInsets = UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0)
        let button = CGRect(x: 341, y: 506, width: 36, height: 41)
        let layout = LiquidGlassMenuLayout(labelFrame: button, bounds: phone, safeInsets: phoneInsets)
        #expect(layout.opensDownward == false)
        #expect(layout.region.maxY == button.maxY)
        #expect(layout.region.maxX == button.maxX)
    }

    @Test func buttonOnTheRightKeepsItsTrailingEdge() {
        let button = CGRect(x: 329, y: 70, width: 44, height: 44)
        let layout = LiquidGlassMenuLayout(labelFrame: button, bounds: screen, safeInsets: insets)
        #expect(layout.region.maxX == button.maxX)
    }

    @Test func panelStaysInsideTheScreen() {
        let button = CGRect(x: 380, y: 70, width: 44, height: 44)   // partly off the right edge
        let layout = LiquidGlassMenuLayout(labelFrame: button, bounds: screen, safeInsets: insets)
        #expect(layout.region.maxX <= screen.maxX - LiquidGlassMenuLayout.margin)
        let narrow = LiquidGlassMenuLayout(
            labelFrame: button, bounds: CGRect(x: 0, y: 0, width: 200, height: 600), safeInsets: .zero
        )
        #expect(narrow.region.width == 200 - LiquidGlassMenuLayout.margin * 2)
        #expect(narrow.region.minX == LiquidGlassMenuLayout.margin)
    }
}

@Suite("LiquidGlassSheetLayout")
struct LiquidGlassSheetLayoutTests {
    @Test func floatingSheetIsInsetAndClear() {
        let layout = LiquidGlassSheetLayout(expansion: 0, screenCornerRadius: 48, isRegularWidth: false)
        #expect(layout.inset == LiquidGlassSheetLayout.floatingInset)
        #expect(layout.bottomCornerRadius == 40)      // concentric with the screen corner
        #expect(layout.opaqueOpacity == 0)
    }

    @Test func fullSheetIsFlushAndOpaque() {
        let layout = LiquidGlassSheetLayout(expansion: 1, screenCornerRadius: 48, isRegularWidth: false)
        #expect(layout.inset == 0)
        #expect(layout.bottomCornerRadius == 0)
        #expect(layout.opaqueOpacity == 1)
    }

    @Test func regularWidthIsGlassWithoutInset() {
        let layout = LiquidGlassSheetLayout(expansion: 1, screenCornerRadius: 0, isRegularWidth: true)
        #expect(layout.inset == 0)
        #expect(layout.opaqueOpacity == 0)
    }

    @Test func expansionFollowsTheSheetTop() {
        let safeTop: CGFloat = 59
        let fullTop = safeTop + LiquidGlassSheetLayout.fullHeightTopOffset
        #expect(LiquidGlassSheetLayout.expansion(sheetTop: 420, windowSafeTop: safeTop) == 0)   // medium
        #expect(LiquidGlassSheetLayout.expansion(sheetTop: fullTop, windowSafeTop: safeTop) == 1)
        let halfway = fullTop + LiquidGlassSheetLayout.transitionDistance / 2
        #expect(abs(LiquidGlassSheetLayout.expansion(sheetTop: halfway, windowSafeTop: safeTop) - 0.5) < 0.001)
    }

    @Test func squareScreensGetNoCornerGuess() {
        #expect(LiquidGlassSheetLayout.screenCornerRadius(windowSafeBottom: 0) == 0)
        #expect(LiquidGlassSheetLayout.screenCornerRadius(windowSafeBottom: 34) > 0)
    }
}

@Suite("Lens controls")
struct LensControlLayoutTests {
    @Test func segmentsSplitTheTrackEvenly() {
        let layout = LiquidGlassSegmentLayout(width: 306, count: 3)
        #expect(layout.segmentWidth == 100)
        #expect(layout.center(of: 1) == 153)
        #expect(layout.index(at: 10) == 0)
        #expect(layout.index(at: 160) == 1)
        #expect(layout.index(at: 500) == 2)
        // The lens can't leave the track.
        #expect(layout.clampedCenter(0) == layout.center(of: 0))
        #expect(layout.clampedCenter(400) == layout.center(of: 2))
    }

    @Test func switchProgressFollowsTheKnob() {
        typealias Layout = LiquidGlassSwitchLayout
        #expect(Layout.progress(forKnobCenter: Layout.offCenter) == 0)
        #expect(Layout.progress(forKnobCenter: Layout.onCenter) == 1)
        let middle = (Layout.offCenter + Layout.onCenter) / 2
        #expect(abs(Layout.progress(forKnobCenter: middle) - 0.5) < 0.001)
        // A drag can't push the knob out of the track.
        #expect(Layout.knobCenter(startingOn: false, translation: -50) == Layout.offCenter)
        #expect(Layout.knobCenter(startingOn: true, translation: 50) == Layout.onCenter)
        #expect(Layout.knobCenter(startingOn: true, translation: -100) == Layout.offCenter)
    }

    @Test func sliderMovesByTheDragAndSnaps() {
        let layout = LiquidGlassSliderLayout(width: 238)              // travel 200
        #expect(layout.travel == 200)
        #expect(layout.knobCenter(for: 0, in: 0...10) == 19)
        #expect(layout.knobCenter(for: 10, in: 0...10) == 219)
        // 50 pt of 200 is a quarter of the range.
        #expect(layout.value(startingAt: 2, translation: 50, in: 0...10, step: nil) == 4.5)
        #expect(layout.value(startingAt: 2, translation: 52, in: 0...10, step: 0.5) == 4.5)
        #expect(layout.value(startingAt: 9, translation: 100, in: 0...10, step: nil) == 10)
    }

    @Test func snappingStaysInBounds() {
        #expect(LiquidGlassSliderLayout.snapped(10.3, in: 0...10, step: 3) == 9)
        #expect(LiquidGlassSliderLayout.snapped(-1, in: 0...10, step: nil) == 0)
        #expect(LiquidGlassSliderLayout.snapped(1.26, in: 1...2, step: 0.25) == 1.25)
    }
}

@Suite("Static glass")
struct StaticGlassTests {
    @Test func glassBlursLiveByDefault() {
        let appearance = GlassAppearance.resolve(for: .regular, colorScheme: .light)
        #expect(appearance.usesLiveBlur)
        #expect(appearance.blurIntensity > 0)
    }

    @Test func staticGlassHasNoBlurAndAStrongerFrost() {
        for scheme in [ColorScheme.light, .dark] {
            let live = GlassAppearance.resolve(for: .regular, colorScheme: scheme)
            let still = GlassAppearance.resolve(for: .regular.liveBlur(false), colorScheme: scheme)
            #expect(still.usesLiveBlur == false)
            #expect(still.blurIntensity == 0)
            #expect(still.fillOpacity > live.fillOpacity)
            #expect(still.rimOpacity == live.rimOpacity)
        }
    }

    @Test func staticTintedGlassKeepsItsTint() {
        let still = GlassAppearance.resolve(for: .regular.tint(.blue).liveBlur(false), colorScheme: .light)
        #expect(still.tintOpacity > 0.5)
        #expect(still.fillOpacity < GlassAppearance.staticFillOpacityLight)
    }

    @Test func buttonsAreStaticUnlessTheyAskForBlur() {
        #expect(LiquidGlass.regular.resolvedForButton.usesLiveBlur == false)
        #expect(LiquidGlass.regular.liveBlur(true).resolvedForButton.usesLiveBlur == true)
    }

    @Test func reduceTransparencyStaysSolid() {
        let appearance = GlassAppearance.resolve(for: .regular.liveBlur(true), colorScheme: .light, reduceTransparency: true)
        #expect(appearance.usesSolidFallback)
        #expect(appearance.usesLiveBlur == false)
    }
}

@Suite("Glass shape kind and shadow image")
@MainActor
struct GlassShapeKindTests {
    @Test func readsKindFromTheShapeType() {
        let size = CGSize(width: 120, height: 44)
        #expect(GlassShapeKind.of(Capsule(), size: size) == .capsule)
        #expect(GlassShapeKind.of(Circle(), size: size) == .circle)
        #expect(GlassShapeKind.of(RoundedRectangle(cornerRadius: 12), size: size) == .roundedRect(radius: 12))
        #expect(GlassShapeKind.of(Rectangle(), size: size) == .other)
    }

    @Test func typeErasedCapsuleIsStillACapsule() {
        let size = CGSize(width: 120, height: 44)
        #expect(GlassShapeKind.of(AnyShape(Capsule()), size: size) == .capsule)
        #expect(GlassShapeKind.of(AnyShape(Capsule()), size: .zero) == .other)
    }

    @Test func cornerRadiusNeverPassesHalfTheShortSide() {
        let size = CGSize(width: 200, height: 40)
        #expect(GlassShapeKind.capsule.cornerRadius(for: size) == 20)
        #expect(GlassShapeKind.roundedRect(radius: 12).cornerRadius(for: size) == 12)
        #expect(GlassShapeKind.roundedRect(radius: 99).cornerRadius(for: size) == 20)
    }

    @Test func shadowImageIsCachedPerWholePointRadius() {
        let first = GlassShadowImage.rendered(cornerRadius: 22.2, opacity: 0.12, blur: 16, scale: 2)
        let second = GlassShadowImage.rendered(cornerRadius: 22.9, opacity: 0.12, blur: 16, scale: 2)
        #expect(first.image === second.image)
        let other = GlassShadowImage.rendered(cornerRadius: 23, opacity: 0.12, blur: 16, scale: 2)
        #expect(first.image !== other.image)
    }

    @Test func shadowImageStretchesAroundAOnePointMiddle() {
        let shadow = GlassShadowImage.rendered(cornerRadius: 10, opacity: 0.2, blur: 8, scale: 2)
        #expect(shadow.image.size.width == shadow.capInset * 2 + 1)
        #expect(abs(shadow.outset - CGFloat(8 * 2 + 4)) < 0.001)
    }

    /// The shadow falls below the glass (like SwiftUI's `y: 4`), and the glass's own area is clear.
    @Test func shadowFallsDownAndLeavesTheGlassClear() throws {
        let shadow = GlassShadowImage.rendered(cornerRadius: 20, opacity: 0.5, blur: 6, offsetY: 4, scale: 1)
        let cgImage = try #require(shadow.image.cgImage)
        let width = cgImage.width, height = cgImage.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let context = try #require(CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        // Row 0 of `pixels` is the image's top.
        func alpha(_ x: Int, _ y: Int) -> UInt8 { pixels[(y * width + x) * 4 + 3] }
        let middle = width / 2
        let glassTop = Int(shadow.outset), glassBottom = height - Int(shadow.outset) - 1
        #expect(alpha(middle, height / 2) == 0)
        #expect(alpha(middle, glassBottom + 4) > alpha(middle, glassTop - 4))
    }
}

@Suite("Sheet glass and the tab bar's scroll view search")
@MainActor
struct SheetAndScrollSearchTests {
    @Test func sheetOutlineIsAKnownKind() {
        let shape = LiquidGlassSheetShape(topRadius: 28, bottomRadius: 40)
        #expect(GlassShapeKind.of(shape, size: CGSize(width: 390, height: 500)) == .sheet(top: 28, bottom: 40))
    }

    @Test func glassWithoutShadowResolvesToNoShadow() {
        var glass = LiquidGlass.regular
        glass.castsShadow = false
        #expect(GlassAppearance.resolve(for: glass, colorScheme: .light).shadowOpacity == 0)
        #expect(GlassAppearance.resolve(for: .regular, colorScheme: .light).shadowOpacity > 0)
    }

    @Test func findsTheOutermostFullScreenScrollViewButNotACarousel() {
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let wrapper = UIView(frame: root.bounds)
        let carousel = UIScrollView(frame: CGRect(x: 0, y: 0, width: 390, height: 120))
        let main = UIScrollView(frame: root.bounds)
        let nested = UIScrollView(frame: root.bounds)
        root.addSubview(carousel)
        root.addSubview(wrapper)
        wrapper.addSubview(main)
        main.addSubview(nested)
        #expect(TabBarSafeAreaApplier.ApplierController.mainScrollView(in: root) === main)
    }

    @Test func scrollViewSearchStopsAtTheDepthLimit() {
        let root = UIView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        var parent = root
        for _ in 0..<5 {
            let child = UIView(frame: root.bounds)
            parent.addSubview(child)
            parent = child
        }
        parent.addSubview(UIScrollView(frame: root.bounds))
        #expect(TabBarSafeAreaApplier.ApplierController.mainScrollView(in: root, maxDepth: 3) == nil)
        #expect(TabBarSafeAreaApplier.ApplierController.mainScrollView(in: root, maxDepth: 6) != nil)
    }
}

@Suite("LiquidGlassContextMenuLayout")
struct LiquidGlassContextMenuLayoutTests {
    private let phone = CGRect(x: 0, y: 0, width: 402, height: 874)
    private let insets = UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0)
    private let card = CGSize(width: 362, height: 81)
    private let menu = CGSize(width: 250, height: 200)

    /// Measured on iOS 26: a full-width card, pressed in its middle, gets the panel ~17 pt below it,
    /// centred under the finger.
    @Test func panelGoesBelowCentredOnTheFinger() {
        let source = CGRect(x: 20, y: 300, width: 362, height: 81)
        let layout = LiquidGlassContextMenuLayout(
            sourceFrame: source, previewSize: card, menuSize: menu,
            bounds: phone, safeInsets: insets, touchX: 201
        )
        #expect(layout.menuIsBelow)
        #expect(layout.menuFrame.minY == layout.previewFrame.maxY + LiquidGlassContextMenuLayout.spacing)
        #expect(abs(layout.menuFrame.midX - 201) < 0.5)
        #expect(layout.menuAnchor == UnitPoint(x: 0.5, y: 0))
    }

    @Test func panelStaysUnderTheViewWhenPressedNearItsEdge() {
        let source = CGRect(x: 20, y: 300, width: 362, height: 81)
        let layout = LiquidGlassContextMenuLayout(
            sourceFrame: source, previewSize: card, menuSize: menu,
            bounds: phone, safeInsets: insets, touchX: 30
        )
        #expect(layout.menuFrame.minX == layout.previewFrame.minX)
        #expect(layout.menuAnchor.x < 0.1)
    }

    @Test func nearTheBottomThePanelGoesAbove() {
        let source = CGRect(x: 20, y: 700, width: 362, height: 81)
        let layout = LiquidGlassContextMenuLayout(
            sourceFrame: source, previewSize: card, menuSize: menu, bounds: phone, safeInsets: insets
        )
        #expect(layout.menuIsBelow == false)
        #expect(layout.menuFrame.maxY == layout.previewFrame.minY - LiquidGlassContextMenuLayout.spacing)
        #expect(layout.previewFrame.minY == source.minY)
    }

    @Test func whenItFitsNeitherWayTheViewMovesUp() {
        let tall = CGSize(width: 362, height: 300)
        let source = CGRect(x: 20, y: 300, width: 362, height: 300)
        let bigMenu = CGSize(width: 250, height: 320)
        let layout = LiquidGlassContextMenuLayout(
            sourceFrame: source, previewSize: tall, menuSize: bigMenu, bounds: phone, safeInsets: insets
        )
        #expect(layout.menuIsBelow)
        #expect(layout.previewFrame.minY < source.minY)
        #expect(layout.menuFrame.maxY <= phone.maxY - insets.bottom - LiquidGlassContextMenuLayout.margin + 0.5)
    }
}

@Suite("Glass union")
struct GlassUnionTests {
    private let namespace = Namespace().wrappedValue

    private func circle(_ frame: CGRect, union: String) -> ResolvedGlassItem {
        ResolvedGlassItem(
            frame: frame, shape: AnyShape(Circle()), glass: .regular,
            appearance: GlassAppearance.resolve(for: .regular, colorScheme: .light),
            union: LiquidGlassUnionKey(id: AnyHashable(union), namespace: namespace), glassID: nil,
            transition: .matchedGeometry, scaleX: 1, scaleY: 1, offset: .zero, touchPoint: .center,
            isPressed: false, pressAmount: 0
        )
    }

    /// iOS 26 joins circles into a capsule; the first circle's shape over the joined frame was a small
    /// circle in its middle.
    @Test func circlesJoinIntoACapsuleSpanningThemAll() {
        let items = (0..<4).map { circle(CGRect(x: CGFloat($0) * 50, y: 0, width: 44, height: 44), union: "format") }
        let merged = ResolvedGlassItem.applyingUnions(items)
        #expect(merged.count == 1)
        #expect(merged[0].frame == CGRect(x: 0, y: 0, width: 194, height: 44))
        let bounds = CGRect(origin: .zero, size: merged[0].frame.size)
        #expect(merged[0].shape.path(in: bounds) == Capsule().path(in: bounds))
    }
}
