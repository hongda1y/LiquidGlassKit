// LiquidGlassTabView.swift — iOS 26's tab view: the system TabView on iOS 26, the glass tab bar below.

import SwiftUI
import UIKit

/// One tab of a `LiquidGlassTabView`: its value, title (a localization key, looked up in the app's main
/// bundle like `Text("…")`) and icon.
public struct LiquidGlassTabViewTab<Value: Hashable>: Identifiable {
    public let value: Value
    public let title: String
    public let icon: LiquidGlassTabItem.Icon

    public var id: Value { value }

    public init(value: Value, title: String, systemImage: String) {
        self.init(value: value, title: title, icon: .system(systemImage))
    }

    public init(value: Value, title: String, image: Image) {
        self.init(value: value, title: title, icon: .image(image))
    }

    public init(value: Value, title: String, icon: LiquidGlassTabItem.Icon) {
        self.value = value
        self.title = title
        self.icon = icon
    }
}

/// The search tab of a `LiquidGlassTabView`, like iOS 26's `Tab(role: .search)`: its value, title, the
/// search text and the field's placeholder (already localized).
public struct LiquidGlassTabViewSearch<Value: Hashable> {
    public let value: Value
    public let title: String
    public var text: Binding<String>
    public var prompt: String

    public init(value: Value, title: String, text: Binding<String>, prompt: String) {
        self.value = value
        self.title = title
        self.text = text
        self.prompt = prompt
    }
}

/// iOS 26's tab view, with its floating glass tab bar, search tab and minimize-on-scroll.
///
/// ```swift
/// LiquidGlassTabView(
///     selection: $tab,
///     tabs: [LiquidGlassTabViewTab(value: .home, title: "Home", systemImage: "house"), …],
///     accentColor: .blue,
///     search: LiquidGlassTabViewSearch(value: .search, title: "Search", text: $query, prompt: "Search")
/// ) { tab in
///     NavigationStack { screen(for: tab) }
/// }
/// ```
///
/// iOS 26+: the system `TabView` (`Tab`, `Tab(role: .search)` with `.searchable` in the toolbar,
/// `.tabBarMinimizeBehavior(.onScrollDown)`). It takes the environment's tint, not `accentColor`, so the
/// tabs' content isn't tinted too.
/// Below it (or under `.liquidGlassRendering(.custom)`): a system `TabView` with its bar hidden and
/// `LiquidGlassTabBar` floating at the bottom. The round search button opens the search tab, and the
/// tab circle goes back to the last tab. Scrolling down minimizes the bar; the content's navigation
/// stacks get the bar's height as bottom safe area; a scroll-edge blur sits behind the bar; the bar
/// hides under the keyboard except in search.
///
/// Put a `NavigationStack` in each tab's content: the safe area and minimize-on-scroll below iOS 26
/// work through the tabs' navigation controllers.
public struct LiquidGlassTabView<Value: Hashable, Content: View>: View {
    @Binding private var selection: Value
    private let tabs: [LiquidGlassTabViewTab<Value>]
    private let accentColor: Color
    private let search: LiquidGlassTabViewSearch<Value>?
    private let content: (Value) -> Content

    @Environment(\.liquidGlassRendering) private var rendering

    public init(
        selection: Binding<Value>,
        tabs: [LiquidGlassTabViewTab<Value>],
        accentColor: Color = .accentColor,
        search: LiquidGlassTabViewSearch<Value>? = nil,
        @ViewBuilder content: @escaping (Value) -> Content
    ) {
        _selection = selection
        self.tabs = tabs
        self.accentColor = accentColor
        self.search = search
        self.content = content
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            systemTabView
        } else {
            glassTabView
        }
        #else
        glassTabView
        #endif
    }

    private var glassTabView: some View {
        GlassTabViewBackport(
            selection: $selection,
            tabs: tabs,
            accentColor: accentColor,
            search: search,
            content: content
        )
    }

    #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private var systemTabView: some View {
        TabView(selection: $selection) {
            ForEach(tabs) { tab in
                Tab(value: tab.value) {
                    content(tab.value)
                } label: {
                    Label {
                        Text(LocalizedStringKey(tab.title))
                    } icon: {
                        Self.image(for: tab.icon)
                    }
                }
            }
            if let search {
                Tab(value: search.value, role: .search) {
                    content(search.value)
                        .searchable(text: search.text, placement: .toolbar, prompt: Text(verbatim: search.prompt))
                } label: {
                    Label {
                        Text(LocalizedStringKey(search.title))
                    } icon: {
                        Image(systemName: "magnifyingglass")
                    }
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }

    private static func image(for icon: LiquidGlassTabItem.Icon) -> Image {
        switch icon {
        case .system(let name): return Image(systemName: name)
        case .image(let image): return image
        }
    }
    #endif
}

// MARK: - Below iOS 26

/// The tab view for iOS 16–25: a system `TabView` with its bar hidden, and the glass tab bar floating
/// at the bottom.
private struct GlassTabViewBackport<Value: Hashable, Content: View>: View {
    @Binding var selection: Value
    let tabs: [LiquidGlassTabViewTab<Value>]
    let accentColor: Color
    let search: LiquidGlassTabViewSearch<Value>?
    let content: (Value) -> Content

    /// The tab to go back to when search closes (`nil`: the first tab).
    @State private var lastBarTab: Value?
    @State private var isKeyboardVisible = false
    /// iOS 26's minimize-on-scroll: the bar shrinks to a circle while you scroll down a tab's content.
    @State private var isBarMinimized = false

    var body: some View {
        // A system TabView with its own bar hidden: its UITabBarController keeps only the visible tab in
        // the window, so switching is as cheap as the system tab bar. (A ZStack of every tab at opacity 0
        // re-laid out every visited tab's stack and lists on each switch, which made switching lag.)
        TabView(selection: $selection) {
            ForEach(allValues, id: \.self) { value in
                content(value)
                    .toolbar(.hidden, for: .tabBar)
                    .tag(value)
            }
        }
        // Screens switch instantly, like the system tab bar. Without this, the bar's settle spring
        // reached the TabView and cross-faded the old and new screens. Only this update loses its
        // animation; animations inside the screens and the bar (outside this modifier) keep theirs.
        .animation(nil, value: selection)
        // Lists and scroll views inside the tabs' navigation stacks get room for the bar, so the last
        // row can scroll above it. (A SwiftUI `safeAreaInset` here didn't reach lists inside the stacks.)
        .background(
            TabBarSafeAreaApplier(
                bottomInset: showsBar ? Self.barReservedHeight : 0,
                refreshKey: AnyHashable(selection),
                // Not in search: there the bar holds the search field.
                canMinimize: showsBar && !isSearching,
                isMinimized: isBarMinimized,
                onMinimize: { minimized in
                    withAnimation(Self.minimizeAnimation) { isBarMinimized = minimized }
                }
            )
        )
        // The bar floats over the content, which scrolls under the glass.
        .overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) {
                if showsBar {
                    // Content scrolling under the bar blurs and fades out, like iOS 26's scroll edge.
                    LiquidGlassScrollEdge(height: Self.barReservedHeight + Self.edgeFadeHeight)
                        .transition(.opacity)
                    tabBar
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            // Animate only the bar hiding for the keyboard, not the whole screen.
            .animation(.easeOut(duration: 0.2), value: showsBar)
        }
        .onAppear {
            if !isSearching { lastBarTab = selection }
        }
        // Each tab starts with the full bar, as on iOS 26.
        .onChange(of: selection) { _ in
            if isBarMinimized {
                withAnimation(Self.minimizeAnimation) { isBarMinimized = false }
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillShowNotification) {
                isKeyboardVisible = true
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillHideNotification) {
                isKeyboardVisible = false
            }
        }
    }

    private var tabBar: some View {
        LiquidGlassTabBar(
            selection: selectionIndex,
            items: tabs.enumerated().map { index, tab in
                LiquidGlassTabItem(id: index, title: tab.title, icon: tab.icon)
            },
            accentColor: accentColor,
            search: search.map { search in
                LiquidGlassTabSearch(text: search.text, isPresented: isSearchOpen, prompt: search.prompt)
            },
            isMinimized: $isBarMinimized
        )
        .padding(.bottom, Self.barBottomPadding)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("liquidGlass.tabBar")
    }

    /// Every tab's value, the search tab last.
    private var allValues: [Value] {
        tabs.map(\.value) + (search.map { [$0.value] } ?? [])
    }

    private var isSearching: Bool {
        search.map { $0.value == selection } ?? false
    }

    /// Like the system tab bar, the bar sits under the keyboard on other tabs. In search it stays,
    /// so the field rides above the keyboard.
    private var showsBar: Bool {
        !isKeyboardVisible || isSearching
    }

    /// The tab to go back to from search.
    private var returnTab: Value? {
        lastBarTab ?? tabs.first?.value
    }

    // Computed, not stored: generic types can't have static stored properties.
    /// The bar shrinking to a circle and growing back: quick, a little springy.
    private static var minimizeAnimation: Animation { .spring(response: 0.4, dampingFraction: 0.78) }
    /// Negative: like iOS 26's bar, it reaches down into the home indicator's area (its bottom edge is
    /// ~22 pt above the screen's bottom on a 34 pt home-indicator inset, measured from the system bar).
    private static var barBottomPadding: CGFloat { -12 }
    /// How far the bottom blur reaches above the bar.
    private static var edgeFadeHeight: CGFloat { 28 }
    /// The bar's height plus its gap above the home indicator.
    private static var barReservedHeight: CGFloat { LiquidGlassTabBarLayout.barHeight + barBottomPadding }

    /// The bar's selection: the active tab, or the last one while search is open.
    private var selectionIndex: Binding<Int> {
        Binding(
            get: {
                let shown = isSearching ? returnTab : selection
                return tabs.firstIndex { $0.value == shown } ?? 0
            },
            set: { index in
                guard tabs.indices.contains(index) else { return }
                let value = tabs[index].value
                lastBarTab = value
                Self.withoutAnimation { selection = value }
            }
        )
    }

    /// The bar changes tabs inside its selection spring. The screens switch instantly, like the system
    /// tab bar, so the spring doesn't animate every view that reads the selection.
    private static func withoutAnimation(_ change: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, change)
    }

    /// Search is open exactly when the search tab is selected.
    private var isSearchOpen: Binding<Bool> {
        Binding(
            get: { isSearching },
            set: { isOpen in
                guard let search else { return }
                // Keeps the bar's morph animation: the bar draws search open or closed from this
                // change. The TabView ignores animation on tab changes, so the screens still swap
                // instantly.
                if isOpen {
                    if !isSearching { lastBarTab = selection }
                    selection = search.value
                } else if let returnTab {
                    selection = returnTab
                }
            }
        )
    }
}
