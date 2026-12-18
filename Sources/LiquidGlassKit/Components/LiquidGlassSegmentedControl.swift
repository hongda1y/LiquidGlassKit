// LiquidGlassSegmentedControl.swift — iOS 26's segmented control, whose thumb turns into a lens.

import SwiftUI
import UIKit

/// One segment: a title, an icon, or both.
public struct LiquidGlassSegment<ID: Hashable>: Identifiable {
    public let id: ID
    public let title: LocalizedStringKey?
    public let systemImage: String?
    /// Your own label (your fonts and colours) for "selected" / "not selected", used instead of the
    /// title and icon.
    let customLabel: ((Bool?) -> AnyView)?

    public init(id: ID, title: LocalizedStringKey? = nil, systemImage: String? = nil) {
        self.id = id
        self.title = title
        self.systemImage = systemImage
        self.customLabel = nil
    }

    /// A segment drawn with your own label; `isSelected` lets it style the selected segment (`nil` on
    /// iOS 26, where the system picker styles selection itself).
    public init<Label: View>(id: ID, @ViewBuilder label: @escaping (_ isSelected: Bool?) -> Label) {
        self.id = id
        self.title = nil
        self.systemImage = nil
        self.customLabel = { AnyView(label($0)) }
    }
}

/// iOS 26's segmented control.
///
/// ```swift
/// LiquidGlassSegmentedControl(selection: $filter, segments: [
///     LiquidGlassSegment(id: .pending, title: "Pending"),
///     LiquidGlassSegment(id: .approved, title: "Approved"),
///     LiquidGlassSegment(id: .rejected, title: "Rejected")
/// ])
/// ```
///
/// iOS 26+: the system `Picker` with `.segmented` style. Below it: a track with a thumb under the
/// selected segment; pressing swells the thumb into a clear lens that follows the finger and magnifies
/// the segments under it (a tick as it crosses each), and letting go selects the segment under it.
public struct LiquidGlassSegmentedControl<ID: Hashable>: View {
    @Binding private var selection: ID
    private let segments: [LiquidGlassSegment<ID>]

    @Environment(\.liquidGlassRendering) private var rendering

    public init(selection: Binding<ID>, segments: [LiquidGlassSegment<ID>]) {
        self._selection = selection
        self.segments = segments
    }

    /// One segment per id, each drawn with your own label (your fonts and colours); the label is told
    /// whether its segment is selected, or `nil` on iOS 26, where the system picker styles selection.
    public init<Label: View>(
        selection: Binding<ID>, ids: [ID], @ViewBuilder label: @escaping (_ id: ID, _ isSelected: Bool?) -> Label
    ) {
        self._selection = selection
        self.segments = ids.map { id in LiquidGlassSegment(id: id) { isSelected in label(id, isSelected) } }
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            Picker(selection: $selection) {
                ForEach(segments) { segment in
                    SegmentLabel(segment: segment, isSelected: nil).tag(segment.id)
                }
            } label: {
                EmptyView()
            }
            .pickerStyle(.segmented)
        } else {
            CustomSegmentedControl(selection: $selection, segments: segments)
        }
        #else
        CustomSegmentedControl(selection: $selection, segments: segments)
        #endif
    }
}

/// Where each segment sits in the track. Pure, so it can be unit tested.
public struct LiquidGlassSegmentLayout: Equatable {
    /// Space between the track's edge and the thumb (regular size).
    public static let inset: CGFloat = 3
    /// The track's height (regular size).
    public static let height: CGFloat = 36
    /// `.large` and bigger, measured from iOS 26's large segmented control: ~47 pt tall, the thumb
    /// nearly filling it.
    public static let largeHeight: CGFloat = 47
    public static let largeInset: CGFloat = 1.5

    /// Track height and thumb inset for a control size.
    public static func metrics(for controlSize: ControlSize) -> (height: CGFloat, inset: CGFloat) {
        switch controlSize {
        case .mini, .small, .regular:
            return (height, inset)
        default:
            return (largeHeight, largeInset)
        }
    }
    /// The lens is wider and taller than the thumb, so it pokes out of the track like the iOS 26 one.
    public static let lensWidthScale: CGFloat = 1.2
    public static let lensHeightScale: CGFloat = 1.45
    /// The same as the tab bar's lens.
    public static let magnification: CGFloat = LiquidGlassTabBarLayout.magnification

    public let width: CGFloat
    public let count: Int
    /// Space between the track's edge and the thumb.
    public let thumbInset: CGFloat

    public init(width: CGFloat, count: Int, thumbInset: CGFloat = LiquidGlassSegmentLayout.inset) {
        self.width = width
        self.count = count
        self.thumbInset = thumbInset
    }

    public var segmentWidth: CGFloat {
        guard count > 0 else { return 0 }
        return max(0, width - thumbInset * 2) / CGFloat(count)
    }

    public func center(of index: Int) -> CGFloat {
        thumbInset + segmentWidth * (CGFloat(index) + 0.5)
    }

    public func index(at xPosition: CGFloat) -> Int {
        guard count > 0, segmentWidth > 0 else { return 0 }
        let raw = Int(((xPosition - thumbInset) / segmentWidth).rounded(.down))
        return min(max(raw, 0), count - 1)
    }

    /// `x` kept so the thumb stays inside the track.
    public func clampedCenter(_ xPosition: CGFloat) -> CGFloat {
        guard count > 0 else { return width / 2 }
        return min(max(xPosition, center(of: 0)), center(of: count - 1))
    }
}

private struct SegmentLabel<ID: Hashable>: View {
    let segment: LiquidGlassSegment<ID>
    /// `nil`: the system picker styles selection (iOS 26).
    let isSelected: Bool?

    var body: some View {
        if let customLabel = segment.customLabel {
            customLabel(isSelected)
        } else {
            titleAndIcon
        }
    }

    private var titleAndIcon: some View {
        HStack(spacing: 5) {
            if let systemImage = segment.systemImage {
                Image(systemName: systemImage)
            }
            if let title = segment.title {
                Text(title).lineLimit(1)
            }
        }
        .font(.subheadline.weight(isSelected == true ? .semibold : .medium))
    }
}

private struct CustomSegmentedControl<ID: Hashable>: View {
    @Binding var selection: ID
    let segments: [LiquidGlassSegment<ID>]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize

    @State private var width: CGFloat = 0
    /// The finger's x while pressing.
    @State private var dragX: CGFloat?
    @State private var hoverIndex: Int?

    private var metrics: (height: CGFloat, inset: CGFloat) { LiquidGlassSegmentLayout.metrics(for: controlSize) }
    private var trackHeight: CGFloat { metrics.height }
    private var thumbHeight: CGFloat { metrics.height - metrics.inset * 2 }
    private var layout: LiquidGlassSegmentLayout {
        LiquidGlassSegmentLayout(width: width, count: segments.count, thumbInset: metrics.inset)
    }
    private var isDark: Bool { colorScheme == .dark }
    private var isPressing: Bool { dragX != nil }
    private var selectedIndex: Int { segments.firstIndex { $0.id == selection } ?? 0 }
    private var thumbCenter: CGFloat { dragX.map(layout.clampedCenter) ?? layout.center(of: selectedIndex) }
    /// Wider than a segment by 20 %, but never more than 12 pt: on a wide segment a full 20 % ran
    /// past the screen edge (iOS 26's lens only pokes a little out of the track).
    private var lensWidth: CGFloat {
        let segment = layout.segmentWidth
        return segment + min(segment * (LiquidGlassSegmentLayout.lensWidthScale - 1), 12)
    }
    /// Taller than the thumb by 45 %, at most 16 pt.
    private var lensHeight: CGFloat {
        thumbHeight + min(thumbHeight * (LiquidGlassSegmentLayout.lensHeightScale - 1), 16)
    }

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color(uiColor: .tertiarySystemFill))
            thumb
            segmentRow(hidesUnderLens: true)
        }
        .frame(height: trackHeight)
        // An overlay, so the lens (taller than the track) never sizes the track: inside the ZStack it
        // stretched the track past its frame, and the content below covered the overflow.
        .overlay(alignment: .leading) { lens }
        // Like the tab bar, the whole control swells while pressed (+~16 pt across, shared rule).
        .scaleEffect(isPressing ? GlassAppearance.pressedScale(for: CGSize(width: width, height: trackHeight)) : 1)
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { width = proxy.size.width }
                    .onChange(of: proxy.size.width) { width = $0 }
            }
        )
        .contentShape(Capsule())
        .gesture(dragGesture, including: isEnabled ? .all : .none)
        .opacity(isEnabled ? 1 : 0.5)
        .accessibilityElement(children: .contain)
    }

    private func segmentRow(hidesUnderLens: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(segments.enumerated()), id: \.element.id) { index, segment in
                let isSelected = index == (hoverIndex ?? selectedIndex)
                SegmentLabel(segment: segment, isSelected: isSelected)
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .opacity(hidesUnderLens ? visibilityOutsideLens(of: index) : 1)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(index == selectedIndex ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { selection = segment.id }
                    .accessibilityHidden(!hidesUnderLens)
            }
        }
        .padding(.horizontal, metrics.inset)
    }

    /// 0 under the middle of the lens, so only the lens's magnified copy shows there.
    private func visibilityOutsideLens(of index: Int) -> Double {
        guard isPressing, layout.segmentWidth > 0 else { return 1 }
        let distance = abs(layout.center(of: index) - thumbCenter)
        let fade = (distance - lensWidth * 0.3) / (layout.segmentWidth * 0.45)
        return Double(min(max(fade, 0), 1))
    }

    @ViewBuilder
    private var thumb: some View {
        if width > 0, !segments.isEmpty {
            LensThumb(isDark: isDark)
                .frame(width: layout.segmentWidth,
                       height: thumbHeight)
                .offset(x: thumbCenter - layout.segmentWidth / 2)
                .opacity(isPressing ? 0 : 1)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var lens: some View {
        if width > 0, !segments.isEmpty {
            let lensOffset = thumbCenter - lensWidth / 2
            ZStack {
                segmentRow(hidesUnderLens: false)
                    .frame(width: width, height: trackHeight)
                    .scaleEffect(LiquidGlassSegmentLayout.magnification,
                                 anchor: UnitPoint(x: thumbCenter / width, y: 0.5))
                    .offset(x: -lensOffset)
                    .frame(width: lensWidth, height: lensHeight, alignment: .leading)
            }
            .frame(width: lensWidth, height: lensHeight)
            .clipShape(Capsule())
            .overlay(LensGlass(isDark: isDark))
            .scaleEffect(isPressing ? 1 : 0.7)
            .offset(x: lensOffset)
            .opacity(isPressing ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let index = layout.index(at: value.location.x)
                if dragX == nil {
                    // Press: the thumb swells into the lens, which jumps to the finger.
                    withAnimation(GlassMotion.lensPress) {
                        dragX = value.location.x
                        hoverIndex = index
                    }
                    return
                }
                // Drag: the lens sticks to the finger with no lag.
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) { dragX = value.location.x }
                if index != hoverIndex {
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(.easeOut(duration: 0.15)) { hoverIndex = index }
                }
            }
            .onEnded { _ in
                let index = hoverIndex ?? selectedIndex
                withAnimation(GlassMotion.lensRelease) {
                    if segments.indices.contains(index) {
                        selection = segments[index].id
                    }
                    dragX = nil
                    hoverIndex = nil
                }
            }
    }
}
