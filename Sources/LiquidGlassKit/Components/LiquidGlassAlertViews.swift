// LiquidGlassAlertViews.swift — the glass alert card, the glass dialog, and their buttons and fields.

import SwiftUI
import UIKit

// MARK: - Look

/// The numbers behind the glass alert and dialog, measured from iOS 26's system alert on an iPhone 17
/// Pro simulator (3× screenshots and per-frame recordings, light mode).
public enum LiquidGlassAlertLook {
    /// The alert card's width; at accessibility text sizes it may grow to `alertMaxWidthLargeText`.
    public static let alertWidth: CGFloat = 320
    public static let alertMaxWidthLargeText: CGFloat = 500
    /// Buttons and text fields are `buttonHeight` tall and sit `buttonInset` in from the card's sides and
    /// bottom, `buttonSpacing` apart.
    public static let buttonHeight: CGFloat = 48
    public static let buttonInset: CGFloat = 16
    public static let buttonSpacing: CGFloat = 8
    public static let cardCornerRadius: CGFloat = 35
    /// A label too long for an alert button first widens the alert, up to `screenMargin` from the
    /// screen's sides, then shrinks to fit on one line, down to `minimumLabelScale` (iOS 26 does both).
    public static let screenMargin: CGFloat = 18
    public static let buttonLabelPadding: CGFloat = 12
    public static let minimumLabelScale: CGFloat = 0.5
    /// The title and message: in from the card's sides, and below its top edge.
    public static let textPadding: CGFloat = 30
    public static let textTopPadding: CGFloat = 25
    public static let titleMessageSpacing: CGFloat = 7
    /// The dialog's width on iPad and in landscape.
    public static let dialogMaxWidth: CGFloat = 420
    public static let dialogCancelHeight: CGFloat = 56
    /// The alert starts a little larger and settles into place while fading in (no bounce), and shrinks
    /// toward `alertClosingScale` while fading out.
    public static let alertHiddenScale: CGFloat = 1.1
    public static let alertClosingScale: CGFloat = 0.85

    public static func backdropOpacity(isDark: Bool) -> Double { isDark ? 0.45 : 0.2 }
    /// A wash under the card's content over the glass, so text on a busy screen stays readable.
    static func cardWash(isDark: Bool) -> Color {
        // Measured against iOS 26: its card reads ~7 % white in dark mode, ~92 % in light.
        Color(white: isDark ? 0 : 1, opacity: isDark ? 0.4 : 0.35)
    }
    /// The flat grey of the buttons and text fields (iOS 26: no rim, no frost).
    /// Measured on iOS 26's card: ~28 % grey in light mode (`systemFill` is 20 %), ~26 % in dark.
    static var controlFill: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 120 / 255, green: 120 / 255, blue: 128 / 255, alpha: 0.26)
                : UIColor(red: 120 / 255, green: 120 / 255, blue: 128 / 255, alpha: 0.28)
        })
    }

    /// Opening: the card settles from `alertHiddenScale` in ~0.3 s without overshooting...
    static var alertScaleInAnimation: Animation { .spring(response: 0.34, dampingFraction: 1) }
    /// ...and is mostly opaque within ~0.08 s.
    static var alertFadeInAnimation: Animation { .easeOut(duration: 0.12) }
    /// The screen dims more slowly than the card appears.
    static var dimInAnimation: Animation { .easeOut(duration: 0.28) }
    /// Closing: the card shrinks and fades in ~0.18 s; the dimming lifts in ~0.24 s.
    static var alertCloseAnimation: Animation { .easeOut(duration: 0.2) }
    static var dimOutAnimation: Animation { .easeOut(duration: 0.24) }
    /// The dialog's rise: a little slower, settling without a bounce.
    static var dialogOpenAnimation: Animation { .spring(response: 0.42, dampingFraction: 0.86) }
    static var closeAnimation: Animation { .spring(response: 0.3, dampingFraction: 1) }
    /// When the overlay is removed after closing (the close animations have finished by then).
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
    /// The widest button label at full size, on one line.
    var labelWidth: CGFloat = 0

    var buttons: Int { cancel + others }
}

private struct GlassAlertCountsKey: PreferenceKey {
    static let defaultValue = GlassAlertCounts()

    static func reduce(value: inout GlassAlertCounts, nextValue: () -> GlassAlertCounts) {
        let next = nextValue()
        value.cancel += next.cancel
        value.others += next.others
        value.fields += next.fields
        value.labelWidth = max(value.labelWidth, next.labelWidth)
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

/// The alert's title and message, read by VoiceOver as one heading.
struct GlassAlertTitle<Message: View>: View {
    let title: Text
    let message: Message
    let hasMessage: Bool

    var body: some View {
        Group {
            if hasMessage {
                VStack(alignment: .leading, spacing: LiquidGlassAlertLook.titleMessageSpacing) {
                    title
                        .font(.headline)
                        .foregroundStyle(.primary)
                    message
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                // iOS 26: a title with no message is regular weight and centred.
                title
                    .font(.body)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The alert card over the dimmed screen. `header` is the title and message (`GlassAlertTitle`) or the
/// caller's own content.
struct GlassAlertOverlay<Header: View, Actions: View>: View {
    let header: Header
    let actions: Actions
    /// No buttons in `actions`: add an OK button (as SwiftUI's alert does), or show none.
    let addsOKButton: Bool
    /// A tap outside the card closes it and runs the cancel button's action.
    let dismissesOnBackgroundTap: Bool

    @EnvironmentObject private var model: GlassModalModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @AccessibilityFocusState private var isTitleFocused: Bool
    @State private var counts = GlassAlertCounts()
    @State private var hasOpened = false

    private typealias Look = LiquidGlassAlertLook

    /// Whether the user can close it without the app: a button, or a tap outside.
    private var isDismissible: Bool { counts.buttons > 0 || addsOKButton || dismissesOnBackgroundTap }
    private var showsButtons: Bool { counts.buttons > 0 || addsOKButton }

    /// 320 pt, or wider so the longest button label fits at full size (the padding around the card
    /// caps it); the label shrinks if it still doesn't.
    private var cardWidth: CGFloat {
        let base = dynamicTypeSize.isAccessibilitySize ? Look.alertMaxWidthLargeText : Look.alertWidth
        let needed = counts.labelWidth + 2 * (Look.buttonLabelPadding + Look.buttonInset)
        return max(base, ceil(needed))
    }

    var body: some View {
        // Each part has its own curve (see `LiquidGlassAlertLook`), whatever transaction changed `isShown`.
        ZStack {
            GlassModalBackdrop(isShown: model.isShown)
                .animation(model.isShown ? Look.dimInAnimation : Look.dimOutAnimation, value: model.isShown)
                .onTapGesture {
                    if dismissesOnBackgroundTap { model.cancel() }
                }
            card
                .frame(maxWidth: cardWidth)
                .scaleEffect(model.isShown ? 1 : (hasOpened ? Look.alertClosingScale : Look.alertHiddenScale))
                .animation(model.isShown ? Look.alertScaleInAnimation : Look.alertCloseAnimation, value: model.isShown)
                .opacity(model.isShown ? 1 : 0)
                .animation(model.isShown ? Look.alertFadeInAnimation : Look.alertCloseAnimation, value: model.isShown)
                // The width is capped here, `screenMargin` from the screen's sides.
                .padding(.horizontal, Look.screenMargin)
                .padding(.vertical, 24)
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
            if showsButtons {
                buttons
                    .padding(.horizontal, Look.buttonInset)
                    .padding(.bottom, Look.buttonInset)
            }
        }
        .background(shape.fill(Look.cardWash(isDark: colorScheme == .dark)))
        .liquidGlassEffect(.regular, in: shape)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) {
            if isDismissible { model.cancel() }
        }
    }

    private var textAndFields: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .accessibilityFocused($isTitleFocused)
            if counts.fields > 0 {
                // Fields line up with the buttons, not the text.
                VStack(spacing: Look.buttonSpacing) { actions.glassAlertSlot(.fields) }
                    .padding(.top, 18)
                    .padding(.horizontal, Look.buttonInset - Look.textPadding)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Look.textPadding)
        .padding(.top, Look.textTopPadding)
        .padding(.bottom, showsButtons ? (counts.fields > 0 ? 20 : 18) : Look.textTopPadding)
    }

    @ViewBuilder
    private var buttons: some View {
        if counts.buttons == 0 {
            // SwiftUI's alert adds an OK button when there's none.
            Button { model.dismiss() } label: { Text("OK") }
                .buttonStyle(GlassAlertButtonLook(role: .cancel, isDialogCancel: false))
        } else if counts.buttons <= 2 {
            ViewThatFits(in: .horizontal) {
                GlassAlertButtonRow(spacing: Look.buttonSpacing) {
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
        VStack(spacing: Look.buttonSpacing) {
            actions.glassAlertSlot(.others)
            actions.glassAlertSlot(.cancel)
        }
    }

    private func open() {
        // A turn later, once the counts are in and the card is laid out.
        DispatchQueue.main.async {
            // Animated by the curves on the backdrop and card.
            model.isShown = true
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
                    .labelStyle(.titleOnly)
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
            VStack(spacing: Look.buttonSpacing) { actions.glassAlertSlot(.others) }
                .padding(Look.buttonInset)
                // iOS 26 shows a dialog's labels without their icons.
                .labelStyle(.titleOnly)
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
            // iOS 26: like the alert's — a bold title over a grey message, leading.
            VStack(alignment: .leading, spacing: Look.titleMessageSpacing) {
                if let title {
                    title
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .accessibilityAddTraits(.isHeader)
                }
                if hasMessage {
                    message
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Look.textPadding)
            .padding(.top, Look.textTopPadding)
            .padding(.bottom, 12)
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
            // Laid out at its ideal size, never drawn: how wide the label wants to be.
            configuration.label
                .font(.body.weight(.medium))
                .lineLimit(1)
                .fixedSize()
                .hidden()
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: GlassAlertCountsKey.self,
                            value: GlassAlertCounts(
                                cancel: isCancel ? 1 : 0, others: isCancel ? 0 : 1,
                                labelWidth: proxy.size.width
                            )
                        )
                    }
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

/// A capsule with the kit's press zoom and stretch. Alert and dialog buttons: a flat grey capsule on
/// the card (`LiquidGlass.flat()`). The dialog's cancel button: its own regular glass, bold, under the card.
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private typealias Look = LiquidGlassAlertLook

    var body: some View {
        configuration.label
            .font(isDialogCancel ? .body.weight(.semibold) : .body.weight(.medium))
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            // One line, shrinking to fit, as iOS 26 does; accessibility text sizes wrap instead.
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : Look.minimumLabelScale)
            .padding(.horizontal, Look.buttonLabelPadding)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: isDialogCancel ? Look.dialogCancelHeight : Look.buttonHeight)
            .contentShape(Capsule())
            .modifier(GlassButtonInteraction(glass: glass, shape: Capsule(), isPressed: configuration.isPressed))
    }

    private var glass: LiquidGlass {
        // iOS 26: a flat grey capsule on the card; the dialog's cancel button is its own glass.
        let glass = isDialogCancel ? LiquidGlass.regular : LiquidGlass.regular.tint(Look.controlFill).flat()
        return glass.interactive(isEnabled)
    }

    private var foreground: AnyShapeStyle {
        if !isEnabled { return AnyShapeStyle(.tertiary) }
        return role == .destructive ? AnyShapeStyle(Color.red) : AnyShapeStyle(.primary)
    }
}

// MARK: - Fields

/// Alert text fields: a grey capsule, shown only in the fields pass; the first takes the keyboard.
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
                // iOS 26: a grey capsule as tall as the buttons.
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .frame(minHeight: LiquidGlassAlertLook.buttonHeight)
                .background(Capsule().fill(LiquidGlassAlertLook.controlFill))
                .onAppear {
                    guard model.claimAutofocus() else { return }
                    // After the alert starts growing, so the keyboard comes up with it.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { isFocused = true }
                }
        }
    }
}
