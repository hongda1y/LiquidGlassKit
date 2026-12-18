// LiquidGlassTabBar.swift — a floating glass tab bar that behaves like iOS 26's.

import SwiftUI
import UIKit

/// What the tab bar's search button controls: the search text, whether search is open, and the
/// placeholder shown in the field.
public struct LiquidGlassTabSearch {
    public var text: Binding<String>
    public var isPresented: Binding<Bool>
    public var prompt: String
    /// Bring up the keyboard as soon as search opens. Off by default, like iOS 26: the field opens
    /// first and you tap it to type.
    public var autoFocus: Bool

    public init(
        text: Binding<String>,
        isPresented: Binding<Bool>,
        prompt: String = "Search",
        autoFocus: Bool = false
    ) {
        self.text = text
        self.isPresented = isPresented
        self.prompt = prompt
        self.autoFocus = autoFocus
    }
}

/// One tab: an icon (SF Symbol or asset image) and a short title.
///
/// The title is a localization key, looked up in the app's main bundle like `Text("…")`.
public struct LiquidGlassTabItem: Identifiable, Equatable {
    public enum Icon: Equatable {
        case system(String)
        /// An asset image; drawn as a template so it takes the tab's colour.
        case image(Image)
    }

    public let id: Int
    public let title: String
    public let icon: Icon

    public init(id: Int, title: String, systemImage: String) {
        self.init(id: id, title: title, icon: .system(systemImage))
    }

    public init(id: Int, title: String, image: Image) {
        self.init(id: id, title: title, icon: .image(image))
    }

    public init(id: Int, title: String, icon: Icon) {
        self.id = id
        self.title = title
        self.icon = icon
    }
}

/// Draws a tab icon at a given point size.
struct TabIconView: View {
    let icon: LiquidGlassTabItem.Icon
    let size: CGFloat

    var body: some View {
        switch icon {
        case .system(let name):
            Image(systemName: name)
                .font(.system(size: size, weight: .medium))
        case .image(let image):
            image
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: size + 4, height: size + 4)
        }
    }
}

/// A floating capsule of glass with an icon and title per tab, like the iOS 26 tab bar.
///
/// Behaves like the system bar: the selected tab sits on a soft pill. Press the bar and the pill swells
/// into a clear glass lens, taller than the bar, that sticks to your finger and magnifies the tabs under
/// it. Sliding across tabs gives a selection tick; the tab under the lens is selected when you let go,
/// and the lens shrinks back into the pill there. (The magnifying is a scaled copy of the tabs, not
/// real refraction.)
///
/// Pass a `LiquidGlassTabSearch` to get the iOS 26 search button: a glass circle beside the bar. Tapping
/// it shrinks the bar into a circle showing the current tab and opens a glass search field; tapping
/// that circle closes search again.
///
/// Pass `isMinimized` to get iOS 26's minimize-on-scroll: while it's true the bar shrinks into a small
/// circle showing the current tab (and the search button into a smaller circle). Tapping that circle
/// sets it back to false. The app decides when to minimize, usually on scrolling down.
public struct LiquidGlassTabBar: View {
    @Binding private var selection: Int
    @Binding private var isMinimized: Bool
    private let items: [LiquidGlassTabItem]
    private let accentColor: Color

    @Environment(\.colorScheme) private var colorScheme
    @State private var barWidth: CGFloat = 0
    /// The finger's x position in the bar while it's down.
    @State private var dragX: CGFloat?
    /// The tab under the finger while it's down; becomes the selection on release.
    @State private var hoverIndex: Int?
    /// The tab just released on, shown as selected while the lens settles into it. It becomes the
    /// `selection` (and the app swaps screens) only once the lens has settled.
    @State private var pendingSelection: Int?

    private let search: LiquidGlassTabSearch?
    @FocusState private var isSearchFocused: Bool
    /// A brief squash (wider, flatter) after each search change; springing out of it gives the wobble.
    @State private var isSquashed = false

    public init(
        selection: Binding<Int>,
        items: [LiquidGlassTabItem],
        accentColor: Color = .accentColor,
        search: LiquidGlassTabSearch? = nil,
        isMinimized: Binding<Bool> = .constant(false)
    ) {
        _selection = selection
        _isMinimized = isMinimized
        self.items = items
        self.accentColor = accentColor
        self.search = search
    }

    public var body: some View {
        if let search {
            searchLayout(search)
        } else {
            tabSlot(isCollapsed: isMinimized, search: nil)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, LiquidGlassTabBarLayout.horizontalMargin)
        }
    }

    /// The tabs, interactive pill and lens — the bar's content.
    private var tabContent: some View {
        tabRow(hidesUnderLens: true)
            .background(alignment: .leading) { selectionPill }
            .overlay(alignment: .leading) { lens }
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { barWidth = proxy.size.width }
                        .onChange(of: proxy.size.width) { newWidth in barWidth = newWidth }
                }
            )
            .contentShape(Capsule())
            .highPriorityGesture(dragGesture)
    }

    /// One glass capsule that is the tab bar, or — while searching or minimized — the small circle
    /// showing the current tab. The same glass stays on screen and only changes size, so the morph never
    /// fades the glass out (swapping in a new view did, and looked choppy).
    private func tabSlot(isCollapsed: Bool, search: LiquidGlassTabSearch?) -> some View {
        let barHeight = LiquidGlassTabBarLayout.barHeight
        let size = LiquidGlassTabBarLayout.searchingHeight
        return ZStack {
            tabContent
                // Keep the tabs at full width while the glass shrinks, so they fade instead of squashing.
                .frame(width: isCollapsed && barWidth > 0 ? barWidth : nil)
                .opacity(isCollapsed ? 0 : 1)
                // Gone before the shrinking glass is narrower than the tabs, so no clipping mask is
                // needed (a mask cost an extra drawing pass on every frame).
                .animation(.easeOut(duration: 0.1), value: isCollapsed)
                .allowsHitTesting(!isCollapsed)
            collapsedTabButton(search)
                .opacity(isCollapsed ? 1 : 0)
                .allowsHitTesting(isCollapsed)
                .accessibilityHidden(!isCollapsed)
        }
        .frame(maxWidth: isCollapsed ? size : .infinity)
        .frame(height: isCollapsed ? size : barHeight)
        // The small tab circle reacts to touch like the other glass buttons; the full bar uses its lens.
        .liquidGlassEffect(.regular.interactive(isCollapsed), in: Capsule())
        // While a tab is held the whole bar swells with its tabs, as on iOS 26 (+~16 pt across: a
        // 290 pt bar grows ×1.055, just enough to touch the search circle). The press and release
        // springs that move the lens animate this too.
        .scaleEffect(isPressing && !isCollapsed ? barPressScale : 1)
    }

    private var barPressScale: CGFloat {
        GlassAppearance.pressedScale(for: CGSize(width: barWidth, height: LiquidGlassTabBarLayout.barHeight))
    }

    /// iOS 26 search, from the system's own behaviour:
    /// - open, keyboard down, no text:  [tab circle] [field]
    /// - typing (field focused):        [field, full width] [✕]
    /// - keyboard down, text kept:      [tab circle] [field] [✕]
    /// ✕ clears the text and drops the keyboard; the tab circle leaves search.
    private func searchLayout(_ search: LiquidGlassTabSearch) -> some View {
        let isOpen = search.isPresented.wrappedValue
        let minimized = isMinimized && !isOpen
        let isTyping = isOpen && isSearchFocused
        let showsClose = isOpen && (isSearchFocused || !search.text.wrappedValue.isEmpty)
        let spacing = LiquidGlassTabBarLayout.accessorySpacing
        return HStack(spacing: spacing) {
            tabSlot(isCollapsed: isOpen || minimized, search: search)
                .modifier(SquashEffect(isSquashed: isSquashed && isOpen))
                // Minimized: the tab circle keeps to the left and the search circle to the right.
                .frame(maxWidth: minimized ? .infinity : nil, alignment: .leading)
                // While typing, the tab circle folds away completely and the field takes its room.
                .frame(width: isTyping ? 0 : nil)
                .opacity(isTyping ? 0 : 1)
                .scaleEffect(isTyping ? 0.6 : 1)
                .padding(.trailing, isTyping ? -spacing : 0)
                .allowsHitTesting(!isTyping)
            searchSlot(search)
                .modifier(SquashEffect(isSquashed: isSquashed))
            // Always in the row (just shrunk to nothing when hidden), so it rides up with the keyboard
            // together with the field. Inserting it made it appear at its final spot while the field
            // was still moving. Only its pop — scale and fade — bounces, as on iOS 26.
            closeSearchButton(search)
                .scaleEffect(showsClose ? 1 : 0.3)
                .opacity(showsClose ? 1 : 0)
                .animation(.spring(response: 0.38, dampingFraction: 0.58), value: showsClose)
                .frame(width: showsClose ? LiquidGlassTabBarLayout.searchingHeight : 0)
                .padding(.leading, showsClose ? 0 : -spacing)
                .allowsHitTesting(showsClose)
                .accessibilityHidden(!showsClose)
        }
        // While typing, the field and ✕ spread almost to the screen edges, as on iOS 26.
        .padding(
            .horizontal,
            isTyping ? LiquidGlassTabBarLayout.typingMargin : LiquidGlassTabBarLayout.horizontalMargin
        )
        // Focus changes ride along with the keyboard: smooth, no overshoot, no wobble.
        .animation(Self.focusAnimation, value: isSearchFocused)
        .animation(Self.focusAnimation, value: showsClose)
        .onChange(of: isOpen) { opened in
            wobble()
            if opened, search.autoFocus {
                // A beat so the morph starts before the keyboard pushes the bar up.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { isSearchFocused = true }
            } else if !opened {
                isSearchFocused = false
            }
        }
    }

    private var layout: LiquidGlassTabBarLayout {
        LiquidGlassTabBarLayout(width: barWidth, count: items.count)
    }

    /// The selection as drawn: the tab just released on, until the app has switched to it.
    private var shownSelection: Int {
        pendingSelection ?? selection
    }

    private var selectedIndex: Int {
        items.firstIndex { $0.id == shownSelection } ?? 0
    }

    /// The tab drawn as selected: the one under the finger while pressing, else the selection.
    private var highlightedIndex: Int {
        hoverIndex ?? selectedIndex
    }

    private var isPressing: Bool { dragX != nil }

    // MARK: Tabs

    /// - Parameter hidesUnderLens: For the bar's own tabs: the tab under the lens fades out, so only
    ///   the lens's magnified copy shows there. That keeps the lens clear, with no fill or mask.
    private func tabRow(hidesUnderLens: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                tabLabel(item, isHighlighted: index == highlightedIndex)
                    .opacity(hidesUnderLens ? visibilityOutsideLens(of: index) : 1)
            }
        }
        .padding(LiquidGlassTabBarLayout.inset)
    }

    /// 0 for a tab under the middle of the lens, back to 1 as the lens moves off it.
    private func visibilityOutsideLens(of index: Int) -> Double {
        guard isPressing, layout.itemWidth > 0 else { return 1 }
        let distance = abs(layout.center(of: index) - pillCenter)
        let fade = (distance - lensWidth * 0.3) / (layout.itemWidth * 0.45)
        return Double(min(max(fade, 0), 1))
    }

    private func tabLabel(_ item: LiquidGlassTabItem, isHighlighted: Bool) -> some View {
        let isSelected = item.id == shownSelection
        return VStack(spacing: 2) {
            TabIconView(icon: item.icon, size: 19)
                .frame(height: 24)
            Text(LocalizedStringKey(item.title))
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(isHighlighted ? accentColor : Color.primary)
        .frame(maxWidth: .infinity)
        .frame(height: LiquidGlassTabBarLayout.itemHeight)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { selection = item.id }
    }

    // MARK: Selection pill and lens

    /// Under the finger while pressing (kept inside the bar), else under the selected tab.
    private var pillCenter: CGFloat {
        dragX.map(layout.clampedCenter) ?? layout.center(of: selectedIndex)
    }

    /// The soft pill under the selected tab while nothing is pressed.
    @ViewBuilder
    private var selectionPill: some View {
        if barWidth > 0, !items.isEmpty {
            Capsule()
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.08))
                .frame(width: layout.itemWidth, height: LiquidGlassTabBarLayout.itemHeight)
                .offset(x: pillCenter - layout.itemWidth / 2)
                .opacity(isPressing ? 0 : 1)
                .allowsHitTesting(false)
        }
    }

    private var lensWidth: CGFloat { layout.itemWidth * LiquidGlassTabBarLayout.lensWidthScale }
    private var lensHeight: CGFloat { LiquidGlassTabBarLayout.itemHeight * LiquidGlassTabBarLayout.lensHeightScale }
    private var lensAnchor: UnitPoint {
        UnitPoint(x: barWidth > 0 ? pillCenter / barWidth : 0.5, y: 0.5)
    }

    /// A clear glass bubble, wider and taller than a tab, with the tabs magnified inside.
    ///
    /// Built like the iOS 26 lens: clear inside, a bright edge band, a white rim and a soft shadow. Always in the view tree and only faded and scaled.
    /// Clipped with a plain capsule clip — no masks — so pressing and sliding stay smooth.
    @ViewBuilder
    private var lens: some View {
        if barWidth > 0, !items.isEmpty {
            let lensOffset = pillCenter - lensWidth / 2
            // Clear, like the system lens: the bar's tabs under it fade out (see `tabRow`), so it needs
            // no fill to hide them.
            ZStack {
                tabRow(hidesUnderLens: false)
                    .frame(width: barWidth)
                    .scaleEffect(LiquidGlassTabBarLayout.magnification, anchor: lensAnchor)
                    // Line the copy up with the real tabs: bar x = lensOffset sits at the lens's left edge.
                    .offset(x: -lensOffset)
                    .frame(width: lensWidth, height: lensHeight, alignment: .leading)
                    .accessibilityHidden(true)
            }
            .frame(width: lensWidth, height: lensHeight)
            .clipShape(Capsule())
            .overlay(LensGlass(isDark: colorScheme == .dark))
            .scaleEffect(isPressing ? 1 : 0.7)
            .offset(x: lensOffset)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .opacity(isPressing ? 1 : 0)
            .allowsHitTesting(false)
        }
    }

    // MARK: Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let index = layout.index(at: value.location.x)
                if dragX == nil {
                    // Press: the lens swells out of the pill and jumps to the finger.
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
            .onEnded { _ in release() }
    }
}

// MARK: - Release

private extension LiquidGlassTabBar {
    /// How long after release the screen changes: once the lens has settled into the tab.
    static var swapDelay: TimeInterval { 0.28 }

    /// Settles the lens into the tab under it, then selects that tab.
    ///
    /// Swapping screens is the app's heaviest moment: the new screen is laid out, appears and starts
    /// its work over several frames. Run during the settle spring, it made the lens stutter. So the
    /// bar settles first (drawn as selected through `pendingSelection`), and the binding changes once
    /// the bar is still, like the system bar, which also changes screens after its lens lands.
    func release() {
        let index = hoverIndex ?? selectedIndex
        let target = items.indices.contains(index) ? items[index].id : nil
        withAnimation(GlassMotion.lensRelease) {
            if let target, target != selection {
                pendingSelection = target
            }
            dragX = nil
            hoverIndex = nil
        }
        guard let target, target != selection else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.swapDelay) {
            // A later release has picked another tab; that one will switch.
            guard pendingSelection == target else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                selection = target
                pendingSelection = nil
            }
        }
    }
}

// MARK: - Search

private extension LiquidGlassTabBar {
    /// Quick and only slightly springy, like the system morph.
    /// Quick, with a visible overshoot: the glass grows a little past its new size and settles back,
    /// like a liquid.
    static var morphAnimation: Animation { .spring(response: 0.36, dampingFraction: 0.66) }

    /// Matches the keyboard sliding in or out.
    static var focusAnimation: Animation { .spring(response: 0.35, dampingFraction: 1) }

    /// Squash the glass for a moment, then let it spring back with a wobble.
    func wobble() {
        withAnimation(.spring(response: 0.16, dampingFraction: 0.6)) { isSquashed = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.42)) { isSquashed = false }
        }
    }

    var selectedItem: LiquidGlassTabItem? {
        items.indices.contains(selectedIndex) ? items[selectedIndex] : nil
    }

    /// One glass capsule that is the round search button, or — while searching — the search field.
    /// Like the tab slot, the glass stays and only its size changes.
    func searchSlot(_ search: LiquidGlassTabSearch) -> some View {
        let isSearching = search.isPresented.wrappedValue
        let size = LiquidGlassTabBarLayout.searchingHeight
        // The round button is as tall as the bar, or as small as the tab circle while minimized.
        let barHeight = isMinimized && !isSearching ? size : LiquidGlassTabBarLayout.barHeight
        return ZStack(alignment: .leading) {
            searchButtonLabel(search, size: barHeight)
                .opacity(isSearching ? 0 : 1)
                .allowsHitTesting(!isSearching)
            searchFieldContent(search)
                .opacity(isSearching ? 1 : 0)
                .allowsHitTesting(isSearching)
        }
        // Leading alignment: the field's text stays put at the left while the glass grows to the right.
        .frame(width: isSearching ? nil : barHeight, alignment: .leading)
        .frame(maxWidth: isSearching ? .infinity : barHeight, alignment: .leading)
        .frame(height: isSearching ? size : barHeight)
        .clipShape(Capsule())
        // Stays interactive as the field too: pressing it stretches and lights up like liquid glass.
        .liquidGlassEffect(.regular.interactive(), in: Capsule())
    }

    func searchButtonLabel(_ search: LiquidGlassTabSearch, size: CGFloat) -> some View {
        Button {
            withAnimation(Self.morphAnimation) { search.isPresented.wrappedValue = true }
        } label: {
            // A fixed square: the slot is laid out wider than the circle (for the field), and a
            // flexible frame put the icon outside the visible circle.
            Image(systemName: "magnifyingglass")
                .font(.system(size: 21, weight: .medium))
                .foregroundStyle(Color.primary)
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(search.prompt))
    }

    /// While searching or minimized, the tab slot shows the current tab's icon. Tap to close search,
    /// or to bring the full bar back.
    func collapsedTabButton(_ search: LiquidGlassTabSearch?) -> some View {
        let closesSearch = search?.isPresented.wrappedValue == true
        return Button {
            withAnimation(Self.morphAnimation) {
                if closesSearch {
                    search?.isPresented.wrappedValue = false
                } else {
                    isMinimized = false
                }
            }
        } label: {
            TabIconView(icon: selectedItem?.icon ?? .system("square.grid.2x2"), size: 18)
                // Minimized, the icon keeps the selected tab's colour, as on iOS 26.
                .foregroundStyle(closesSearch ? Color.primary : accentColor)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(LocalizedStringKey(selectedItem?.title ?? "")))
        .accessibilityHint(closesSearch ? Text("Closes search") : Text("Shows the tab bar"))
    }

    /// The round ✕ beside the field: clears the text and drops the keyboard, staying in search.
    func closeSearchButton(_ search: LiquidGlassTabSearch) -> some View {
        let size = LiquidGlassTabBarLayout.searchingHeight
        return Button {
            search.text.wrappedValue = ""
            isSearchFocused = false
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .liquidGlassEffect(.regular.interactive(), in: Circle())
        .accessibilityLabel(Text("Cancel search"))
    }

    func searchFieldContent(_ search: LiquidGlassTabSearch) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Color.secondary)
            TextField(search.prompt, text: search.text)
                .font(.system(size: 17))
                .focused($isSearchFocused)
                .submitLabel(.search)
            if !search.text.wrappedValue.isEmpty {
                Button {
                    search.text.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Clear"))
            }
        }
        .padding(.horizontal, 16)
        // Laid out at a fixed minimum width so it doesn't squash while the circle grows.
        .frame(minWidth: 200, maxWidth: .infinity, alignment: .leading)
        .frame(height: LiquidGlassTabBarLayout.searchingHeight)
        // Tapping anywhere on the field (not only on the text) brings up the keyboard.
        .contentShape(Rectangle())
        .onTapGesture { isSearchFocused = true }
    }
}

// MARK: - Squash

/// Wider and flatter while squashed: a drop of liquid hitting its new shape.
private struct SquashEffect: ViewModifier {
    let isSquashed: Bool

    func body(content: Content) -> some View {
        content.scaleEffect(x: isSquashed ? 1.05 : 1, y: isSquashed ? 0.9 : 1)
    }
}

// MARK: - Layout

/// Where each tab sits in the bar. Pure, so it can be unit tested.
public struct LiquidGlassTabBarLayout: Equatable {
    /// Space between the bar's edge and the tabs.
    public static let inset: CGFloat = 4
    public static let itemHeight: CGFloat = 54
    /// Height of the bar and the round search button.
    public static let barHeight: CGFloat = itemHeight + inset * 2
    /// Height of the tab circle and search field while searching.
    public static let searchingHeight: CGFloat = 48
    /// Space between the screen edges and the bar (the bar sets its own side margins).
    public static let horizontalMargin: CGFloat = 16
    /// Side margins while typing in search: the field and ✕ go almost edge to edge.
    public static let typingMargin: CGFloat = 8
    /// Gap between the bar and the search circle.
    public static let accessorySpacing: CGFloat = 10
    /// The lens is wider and taller than a tab, so it pokes out of the bar like the iOS 26 one
    /// (measured: ~96 × 72 pt on screen over a 70 × 52 pt tab, with the bar's ×1.055 press swell).
    public static let lensWidthScale: CGFloat = 1.3
    public static let lensHeightScale: CGFloat = 1.27
    /// How much the tabs under the lens are enlarged. With the bar's press swell this makes iOS 26's
    /// ×1.27 for the held tab.
    public static let magnification: CGFloat = 1.2

    public let width: CGFloat
    public let count: Int

    public init(width: CGFloat, count: Int) {
        self.width = width
        self.count = count
    }

    public var itemWidth: CGFloat {
        guard count > 0 else { return 0 }
        return max(0, width - Self.inset * 2) / CGFloat(count)
    }

    /// The x centre of tab `index`.
    public func center(of index: Int) -> CGFloat {
        Self.inset + itemWidth * (CGFloat(index) + 0.5)
    }

    /// The tab under `x`, clamped to the first and last tab.
    public func index(at xPosition: CGFloat) -> Int {
        guard count > 0, itemWidth > 0 else { return 0 }
        let raw = Int(((xPosition - Self.inset) / itemWidth).rounded(.down))
        return min(max(raw, 0), count - 1)
    }

    /// `x` kept far enough from the ends that the pill stays inside the bar.
    public func clampedCenter(_ xPosition: CGFloat) -> CGFloat {
        guard count > 0 else { return width / 2 }
        return min(max(xPosition, center(of: 0)), center(of: count - 1))
    }
}
