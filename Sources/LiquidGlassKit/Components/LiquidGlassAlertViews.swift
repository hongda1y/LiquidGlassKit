// LiquidGlassAlertViews.swift — the glass alert card, the glass dialog, and their buttons and fields.

import SwiftUI
import UIKit

// MARK: - Look

/// The numbers behind the glass alert and dialog, in one place for tuning against iOS 26.
public enum LiquidGlassAlertLook {
    /// The alert card's width; at accessibility text sizes it may grow to `alertMaxWidthLargeText`.
    public static let alertWidth: CGFloat = 300
    public static let alertMaxWidthLargeText: CGFloat = 500
    /// Buttons sit `buttonInset` in from the card's edge and are `buttonHeight` tall, so their capsule
    /// ends are concentric with the card's corners (`buttonInset + buttonHeight / 2`).
    public static let buttonHeight: CGFloat = 48
    public static let buttonInset: CGFloat = 10
    public static var cardCornerRadius: CGFloat { buttonInset + buttonHeight / 2 }
    public static let textPadding: CGFloat = 22
    /// The dialog's width on iPad and in landscape.
    public static let dialogMaxWidth: CGFloat = 420
    public static let dialogCancelHeight: CGFloat = 56
    /// The alert grows from this scale while fading in, and shrinks a little toward it while fading out.
    public static let alertHiddenScale: CGFloat = 0.86
    public static let alertClosingScale: CGFloat = 0.94

    public static func backdropOpacity(isDark: Bool) -> Double { isDark ? 0.45 : 0.2 }
    /// A wash under the card's content over the glass, so text on a busy screen stays readable.
    static func cardWash(isDark: Bool) -> Color {
        Color(white: isDark ? 0.1 : 1, opacity: isDark ? 0.35 : 0.45)
    }

    /// The alert's pop: a quick spring with a little give, like the glass press.
    static var alertOpenAnimation: Animation { .spring(response: 0.38, dampingFraction: 0.74) }
    /// The dialog's rise: a little slower, settling without a bounce.
    static var dialogOpenAnimation: Animation { .spring(response: 0.42, dampingFraction: 0.86) }
    static var closeAnimation: Animation { .spring(response: 0.3, dampingFraction: 1) }
    /// When the overlay is removed after closing (the close spring has settled by then).
    static let closeDuration: TimeInterval = 0.32
}

// MARK: - Slots

/// The actions are drawn in several passes, each showing only some of them, so the cancel button can
/// go where iOS puts it whatever order they're written in.
enum GlassAlertSlot: Equatable {
    /// Draws nothing; counts buttons and fields.
    case counting
    case fields
    case cancel
    case others
}

struct GlassAlertCounts: Equatable {
    var cancel = 0
    var others = 0
    var fields = 0

    var buttons: Int { cancel + others }
}

private struct GlassAlertCountsKey: PreferenceKey {
    static let defaultValue = GlassAlertCounts()

    static func reduce(value: inout GlassAlertCounts, nextValue: () -> GlassAlertCounts) {
        let next = nextValue()
        value.cancel += next.cancel
        value.others += next.others
        value.fields += next.fields
    }
}

private struct GlassAlertSlotKey: EnvironmentKey {
    static let defaultValue = GlassAlertSlot.others
}

private struct GlassDialogKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var glassAlertSlot: GlassAlertSlot {
        get { self[GlassAlertSlotKey.self] }
        set { self[GlassAlertSlotKey.self] = newValue }
    }

    /// Inside a dialog (the cancel button gets its own glass capsule).
    var isGlassDialog: Bool {
        get { self[GlassDialogKey.self] }
        set { self[GlassDialogKey.self] = newValue }
    }
}

extension View {
    /// The actions as one pass draws them.
    func glassAlertSlot(_ slot: GlassAlertSlot) -> some View {
        buttonStyle(GlassAlertActionStyle())
            .textFieldStyle(GlassAlertFieldStyle())
            .environment(\.glassAlertSlot, slot)
    }

    /// Reads the counts of the actions' buttons and fields.
    func onGlassAlertCounts(_ action: @escaping (GlassAlertCounts) -> Void) -> some View {
        onPreferenceChange(GlassAlertCountsKey.self, perform: action)
    }
}

// MARK: - Backdrop

/// Dims the screen and takes its touches.
struct GlassModalBackdrop: View {
    let isShown: Bool

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Color.black
            .opacity(isShown ? LiquidGlassAlertLook.backdropOpacity(isDark: colorScheme == .dark) : 0)
            .contentShape(Rectangle())
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

// MARK: - Alert

struct GlassAlertOverlay<Actions: View, Message: View>: View {
    let title: Text
    let actions: Actions
    let message: Message
    let hasMessage: Bool

    @EnvironmentObject private var model: GlassModalModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @AccessibilityFocusState private var isTitleFocused: Bool
    @State private var counts = GlassAlertCounts()
    @State private var hasOpened = false

    private typealias Look = LiquidGlassAlertLook

    var body: some View {
        ZStack {
            GlassModalBackdrop(isShown: model.isShown)
            card
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? Look.alertMaxWidthLargeText : Look.alertWidth)
                .scaleEffect(model.isShown ? 1 : (hasOpened ? Look.alertClosingScale : Look.alertHiddenScale))
                .opacity(model.isShown ? 1 : 0)
                .padding(24)
        }
        .background(actions.glassAlertSlot(.counting).frame(width: 0, height: 0).accessibilityHidden(true))
        .onGlassAlertCounts { counts = $0 }
        .onAppear(perform: open)
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: Look.cardCornerRadius, style: .continuous)
        return VStack(spacing: 0) {
            ViewThatFits(in: .vertical) {
                textAndFields
                ScrollView { textAndFields }
            }
            buttons
                .padding(.horizontal, Look.buttonInset)
                .padding(.bottom, Look.buttonInset)
        }
        .background(shape.fill(Look.cardWash(isDark: colorScheme == .dark)))
        .liquidGlassEffect(.regular, in: shape)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { model.cancel() }
    }

    private var textAndFields: some View {
        VStack(alignment: .leading, spacing: 6) {
            title
                .font(.headline)
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
            if hasMessage {
                message
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if counts.fields > 0 {
                VStack(spacing: 8) { actions.glassAlertSlot(.fields) }
                    .padding(.top, 10)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Look.textPadding)
        .padding(.top, Look.textPadding)
        .padding(.bottom, 18)
    }

    @ViewBuilder
    private var buttons: some View {
        if counts.buttons == 0 {
            // SwiftUI's alert adds an OK button when there's none.
            Button { model.dismiss() } label: { Text("OK") }
                .buttonStyle(GlassAlertButtonLook(role: .cancel, isDialogCancel: false))
        } else if counts.buttons <= 2 {
            ViewThatFits(in: .horizontal) {
                GlassAlertButtonRow(spacing: 8) {
                    actions.glassAlertSlot(.cancel)
                    actions.glassAlertSlot(.others)
                }
                stackedButtons
            }
        } else {
            stackedButtons
        }
    }

    private var stackedButtons: some View {
        VStack(spacing: 8) {
            actions.glassAlertSlot(.others)
            actions.glassAlertSlot(.cancel)
        }
    }

    private func open() {
        // A turn later, once the counts are in and the card is laid out.
        DispatchQueue.main.async {
            withAnimation(Look.alertOpenAnimation) { model.isShown = true }
            hasOpened = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { isTitleFocused = true }
        }
    }
}

/// Two buttons of equal width side by side. Its ideal width is what both need at the wider one's
/// width, so `ViewThatFits` stacks them when either label wouldn't fit in half the row.
struct GlassAlertButtonRow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let shown = visible(subviews)
        guard !shown.isEmpty else { return .zero }
        let count = CGFloat(shown.count)
        let widest = shown.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let width = proposal.width ?? (widest * count + spacing * (count - 1))
        let itemWidth = max(0, (width - spacing * (count - 1)) / count)
        let height = shown.map { $0.sizeThatFits(ProposedViewSize(width: itemWidth, height: nil)).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let shown = visible(subviews)
        let count = CGFloat(max(shown.count, 1))
        let itemWidth = max(0, (bounds.width - spacing * (count - 1)) / count)
        var originX = bounds.minX
        for subview in subviews {
            guard shown.contains(where: { $0 == subview }) else {
                subview.place(at: bounds.origin, proposal: .zero)
                continue
            }
            subview.place(
                at: CGPoint(x: originX, y: bounds.minY),
                proposal: ProposedViewSize(width: itemWidth, height: bounds.height)
            )
            originX += itemWidth + spacing
        }
    }

    /// The buttons this pass draws (the others are empty).
    private func visible(_ subviews: Subviews) -> [LayoutSubview] {
        subviews.filter { $0.sizeThatFits(.unspecified) != .zero }
    }
}

// MARK: - Dialog

struct GlassDialogOverlay<Actions: View, Message: View>: View {
    /// `nil`: hidden.
    let title: Text?
    let actions: Actions
    let message: Message
    let hasMessage: Bool

    @EnvironmentObject private var model: GlassModalModel
    @Environment(\.colorScheme) private var colorScheme
    @AccessibilityFocusState private var isHeaderFocused: Bool
    @State private var counts = GlassAlertCounts()
    @State private var panelHeight: CGFloat?

    private typealias Look = LiquidGlassAlertLook

    var body: some View {
        GeometryReader { proxy in
            let safeBottom = proxy.safeAreaInsets.bottom
            // Close to the screen's bottom edge (into the home indicator's area), 8 pt without one.
            let bottomGap: CGFloat = safeBottom > 0 ? max(8, safeBottom - 18) : 8
            ZStack(alignment: .bottom) {
                GlassModalBackdrop(isShown: model.isShown)
                    .onTapGesture { model.cancel() }
                panel
                    .frame(maxWidth: Look.dialogMaxWidth)
                    .padding(.horizontal, 8)
                    .padding(.top, 8)
                    // The reader's frame ends at the safe area; a negative padding reaches past it.
                    .padding(.bottom, bottomGap - safeBottom)
                    .offset(y: model.isShown ? 0 : (panelHeight ?? proxy.size.height) + bottomGap + 24)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea(.keyboard)
        .background(actions.glassAlertSlot(.counting).frame(width: 0, height: 0).accessibilityHidden(true))
        .environment(\.isGlassDialog, true)
        .onGlassAlertCounts { counts = $0 }
    }

    private var panel: some View {
        VStack(spacing: 8) {
            card
            if counts.cancel > 0 {
                actions.glassAlertSlot(.cancel)
            } else {
                // The system dialog adds a Cancel button on iPhone when there's none.
                Button { model.dismiss() } label: { Text("Cancel") }
                    .buttonStyle(GlassAlertButtonLook(role: .cancel, isDialogCancel: true))
            }
        }
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: GlassDialogHeightKey.self, value: proxy.size.height)
            }
        )
        .onPreferenceChange(GlassDialogHeightKey.self) { height in
            guard height > 0 else { return }
            let isFirst = panelHeight == nil
            panelHeight = height
            if isFirst { open() }
        }
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: Look.cardCornerRadius, style: .continuous)
        let rows = VStack(spacing: 0) {
            header
            VStack(spacing: 8) { actions.glassAlertSlot(.others) }
                .padding(Look.buttonInset)
        }
        return ViewThatFits(in: .vertical) {
            rows
            ScrollView { rows }
        }
        .background(shape.fill(Look.cardWash(isDark: colorScheme == .dark)))
        .liquidGlassEffect(.regular, in: shape)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { model.cancel() }
    }

    @ViewBuilder
    private var header: some View {
        if title != nil || hasMessage {
            VStack(spacing: 4) {
                if let title {
                    title
                        .font(.footnote.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                }
                if hasMessage {
                    message.font(.footnote)
                }
            }
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, 2)
            .accessibilityElement(children: .combine)
            .accessibilityFocused($isHeaderFocused)
        }
    }

    private func open() {
        DispatchQueue.main.async {
            withAnimation(Look.dialogOpenAnimation) { model.isShown = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { isHeaderFocused = true }
        }
    }
}

private struct GlassDialogHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

// MARK: - Buttons

/// Turns each action into a glass button in the pass that shows it; it closes the alert, then runs.
struct GlassAlertActionStyle: PrimitiveButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        GlassAlertAction(configuration: configuration)
    }
}

private struct GlassAlertAction: View {
    let configuration: PrimitiveButtonStyleConfiguration

    @EnvironmentObject private var model: GlassModalModel
    @Environment(\.glassAlertSlot) private var slot
    @Environment(\.isGlassDialog) private var isDialog

    private var isCancel: Bool { configuration.role == .cancel }

    var body: some View {
        if slot == .counting {
            Color.clear
                .frame(width: 0, height: 0)
                .preference(
                    key: GlassAlertCountsKey.self,
                    value: isCancel ? GlassAlertCounts(cancel: 1) : GlassAlertCounts(others: 1)
                )
        } else if (slot == .cancel && isCancel) || (slot == .others && !isCancel) {
            Button(role: configuration.role) {
                model.dismiss()
                configuration.trigger()
            } label: {
                configuration.label
            }
            .buttonStyle(GlassAlertButtonLook(role: configuration.role, isDialogCancel: isDialog && isCancel))
            .onAppear {
                if isCancel { model.cancelAction = configuration.trigger }
            }
        }
    }
}

/// A glass capsule with the kit's press zoom and stretch. Alert and dialog buttons: a grey glass
/// capsule on the card. The dialog's cancel button: its own regular glass, bold, under the card.
struct GlassAlertButtonLook: ButtonStyle {
    let role: ButtonRole?
    let isDialogCancel: Bool

    func makeBody(configuration: Configuration) -> some View {
        GlassAlertButtonBody(configuration: configuration, role: role, isDialogCancel: isDialogCancel)
    }
}

private struct GlassAlertButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let role: ButtonRole?
    let isDialogCancel: Bool

    @Environment(\.isEnabled) private var isEnabled

    private typealias Look = LiquidGlassAlertLook

    var body: some View {
        configuration.label
            .font(isDialogCancel ? .body.weight(.semibold) : .body)
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: isDialogCancel ? Look.dialogCancelHeight : Look.buttonHeight)
            .contentShape(Capsule())
            .modifier(GlassButtonInteraction(glass: glass, shape: Capsule(), isPressed: configuration.isPressed))
    }

    private var glass: LiquidGlass {
        let glass = isDialogCancel ? LiquidGlass.regular : LiquidGlass.regular.tint(Color(uiColor: .systemFill))
        return glass.interactive(isEnabled)
    }

    private var foreground: AnyShapeStyle {
        if !isEnabled { return AnyShapeStyle(.tertiary) }
        return role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.primary)
    }
}

// MARK: - Fields

/// Alert text fields: a grey rounded field, shown only in the fields pass; the first takes the keyboard.
struct GlassAlertFieldStyle: TextFieldStyle {
    // swiftlint:disable:next identifier_name
    func _body(configuration: TextField<Self._Label>) -> some View {
        GlassAlertField(field: configuration)
    }
}

private struct GlassAlertField<Field: View>: View {
    let field: Field

    @EnvironmentObject private var model: GlassModalModel
    @Environment(\.glassAlertSlot) private var slot
    @FocusState private var isFocused: Bool

    var body: some View {
        if slot == .counting {
            Color.clear
                .frame(width: 0, height: 0)
                .preference(key: GlassAlertCountsKey.self, value: GlassAlertCounts(fields: 1))
        } else if slot == .fields {
            field
                .focused($isFocused)
                .font(.body)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .frame(minHeight: 40)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(uiColor: .tertiarySystemFill))
                )
                .onAppear {
                    guard model.claimAutofocus() else { return }
                    // After the alert starts growing, so the keyboard comes up with it.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { isFocused = true }
                }
        }
    }
}
