// LiquidGlassAlert.swift — iOS 26's glass alerts and confirmation dialogs, for iOS 16+.

import SwiftUI
import UIKit

// MARK: - Alerts

/// Glass alerts, shaped like SwiftUI's `.alert(…)`.
///
/// ```swift
/// .liquidGlassAlert("Delete Leave?", isPresented: $confirming) {
///     Button("Cancel", role: .cancel) {}
///     Button("Delete", role: .destructive) { delete() }
/// } message: {
///     Text("This can't be undone.")
/// }
/// ```
///
/// iOS 26+: the system alert. Below it (or under `.liquidGlassRendering(.custom)`): a glass card over a
/// dimmed screen, in an overlay on the window, that grows in and fades. Buttons are glass capsules with
/// the kit's press zoom and stretch: two side by side when they fit (cancel on the leading side), else
/// stacked (cancel last); `role: .destructive` is red. `TextField` / `SecureField` in `actions` show
/// above the buttons, and the first one gets the keyboard. No buttons: an OK button.
public extension View {
    func liquidGlassAlert<Actions: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) -> some View {
        modifier(LiquidGlassAlertModifier(
            style: .alert, title: title, isPresented: isPresented,
            actions: actions(), message: message(), hasMessage: Message.self != EmptyView.self
        ))
    }

    func liquidGlassAlert<Actions: View, Message: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) -> some View {
        liquidGlassAlert(Text(titleKey), isPresented: isPresented, actions: actions, message: message)
    }

    func liquidGlassAlert<Actions: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        liquidGlassAlert(Text(titleKey), isPresented: isPresented, actions: actions) { EmptyView() }
    }

    /// Shown while `isPresented` is true and `data` isn't nil; `actions` and `message` get the data.
    func liquidGlassAlert<Data, Actions: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        presenting data: Data?,
        @ViewBuilder actions: (Data) -> Actions,
        @ViewBuilder message: (Data) -> Message
    ) -> some View {
        modifier(LiquidGlassAlertModifier(
            style: .alert, title: title, isPresented: presenting(isPresented, data),
            actions: data.map(actions), message: data.map(message),
            hasMessage: Message.self != EmptyView.self
        ))
    }

    func liquidGlassAlert<Data, Actions: View, Message: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        presenting data: Data?,
        @ViewBuilder actions: (Data) -> Actions,
        @ViewBuilder message: (Data) -> Message
    ) -> some View {
        liquidGlassAlert(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }
}

// MARK: - Custom-content alerts

/// A glass alert with your own content in place of the title and message: chips, a progress view, a
/// picker. SwiftUI's system alert shows only text, so this is the kit's glass card on every version
/// (native `glassEffect` on iOS 26), with the same buttons, fields, dimming and motion as
/// `liquidGlassAlert`.
///
/// ```swift
/// .liquidGlassAlert(isPresented: $choosingNote) {
///     NotePicker(selection: $note)
/// } actions: {
///     Button("Cancel", role: .cancel) {}
///     Button("Clock In") { clockIn() }
/// }
/// ```
///
/// No buttons in `actions`: none are shown (no OK button), so a progress alert stays until
/// `isPresented` goes false. `dismissesOnBackgroundTap` closes it on a tap outside the card and runs
/// the cancel button's action.
public extension View {
    func liquidGlassAlert<AlertContent: View, Actions: View>(
        isPresented: Binding<Bool>,
        dismissesOnBackgroundTap: Bool = false,
        @ViewBuilder content: () -> AlertContent,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        modifier(LiquidGlassCustomAlertModifier(
            isPresented: isPresented, dismissesOnBackgroundTap: dismissesOnBackgroundTap,
            alertContent: content(), actions: actions()
        ))
    }

    /// A custom-content glass alert with no buttons, e.g. a progress alert.
    func liquidGlassAlert<AlertContent: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder content: () -> AlertContent
    ) -> some View {
        liquidGlassAlert(isPresented: isPresented, content: content) { EmptyView() }
    }
}

struct LiquidGlassCustomAlertModifier<AlertContent: View, Actions: View>: ViewModifier {
    @Binding var isPresented: Bool
    let dismissesOnBackgroundTap: Bool
    let alertContent: AlertContent
    let actions: Actions

    @Environment(\.liquidGlassRendering) private var rendering
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.background(
            GlassModalPresenter(isPresented: $isPresented, colorScheme: colorScheme, overlay: overlay)
        )
    }

    private var overlay: some View {
        GlassAlertOverlay(
            header: alertContent, actions: actions,
            addsOKButton: false, dismissesOnBackgroundTap: dismissesOnBackgroundTap
        )
        .glassModalEnvironment(
            colorScheme: colorScheme, layoutDirection: layoutDirection, locale: locale,
            dynamicTypeSize: dynamicTypeSize, rendering: rendering
        )
    }
}

extension View {
    /// The overlay is its own view tree: it gets the presenting place's environment passed on.
    func glassModalEnvironment(
        colorScheme: ColorScheme,
        layoutDirection: LayoutDirection,
        locale: Locale,
        dynamicTypeSize: DynamicTypeSize,
        rendering: LiquidGlassRendering
    ) -> some View {
        environment(\.colorScheme, colorScheme)
            .environment(\.layoutDirection, layoutDirection)
            .environment(\.locale, locale)
            .environment(\.dynamicTypeSize, dynamicTypeSize)
            .environment(\.liquidGlassRendering, rendering)
    }
}

// MARK: - Confirmation dialogs

/// Glass confirmation dialogs (action sheets), shaped like SwiftUI's `.confirmationDialog(…)`.
///
/// iOS 26+: the system dialog. Below it: a glass card of actions that rises from the bottom of the
/// screen, with the cancel button in its own glass capsule under it (a Cancel button is added when
/// there's none). Tapping outside runs the cancel button's action and closes it. iPad: the same,
/// at most `LiquidGlassAlertLook.dialogMaxWidth` wide, centred.
public extension View {
    func liquidGlassConfirmationDialog<Actions: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) -> some View {
        modifier(LiquidGlassAlertModifier(
            style: .dialog(titleVisibility), title: title, isPresented: isPresented,
            actions: actions(), message: message(), hasMessage: Message.self != EmptyView.self
        ))
    }

    func liquidGlassConfirmationDialog<Actions: View, Message: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) -> some View {
        liquidGlassConfirmationDialog(
            Text(titleKey), isPresented: isPresented, titleVisibility: titleVisibility,
            actions: actions, message: message
        )
    }

    func liquidGlassConfirmationDialog<Actions: View>(
        _ titleKey: LocalizedStringKey,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        liquidGlassConfirmationDialog(
            Text(titleKey), isPresented: isPresented, titleVisibility: titleVisibility, actions: actions
        ) { EmptyView() }
    }

    /// Shown while `isPresented` is true and `data` isn't nil; `actions` and `message` get the data.
    func liquidGlassConfirmationDialog<Data, Actions: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        titleVisibility: Visibility = .automatic,
        presenting data: Data?,
        @ViewBuilder actions: (Data) -> Actions,
        @ViewBuilder message: (Data) -> Message
    ) -> some View {
        modifier(LiquidGlassAlertModifier(
            style: .dialog(titleVisibility), title: title, isPresented: presenting(isPresented, data),
            actions: data.map(actions), message: data.map(message),
            hasMessage: Message.self != EmptyView.self
        ))
    }
}

/// True while `isPresented` is and there's data; setting it passes straight through.
private func presenting<Data>(_ isPresented: Binding<Bool>, _ data: Data?) -> Binding<Bool> {
    Binding(
        get: { isPresented.wrappedValue && data != nil },
        set: { isPresented.wrappedValue = $0 }
    )
}

// MARK: - Modifier

enum GlassModalStyle {
    case alert
    case dialog(Visibility)
}

struct LiquidGlassAlertModifier<Actions: View, Message: View>: ViewModifier {
    let style: GlassModalStyle
    let title: Text
    @Binding var isPresented: Bool
    let actions: Actions
    let message: Message
    let hasMessage: Bool

    @Environment(\.liquidGlassRendering) private var rendering
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), rendering == .automatic {
            systemBody(content)
        } else {
            customBody(content)
        }
        #else
        customBody(content)
        #endif
    }

    @ViewBuilder
    private func systemBody(_ content: Content) -> some View {
        switch style {
        case .alert:
            content.alert(title, isPresented: $isPresented, actions: { actions }, message: { message })
        case .dialog(let visibility):
            content.confirmationDialog(
                title, isPresented: $isPresented, titleVisibility: visibility,
                actions: { actions }, message: { message }
            )
        }
    }

    private func customBody(_ content: Content) -> some View {
        content.background(
            GlassModalPresenter(isPresented: $isPresented, colorScheme: colorScheme, overlay: overlay)
        )
    }

    /// The overlay is its own view tree: it gets this place's environment passed on.
    private var overlay: some View {
        overlayContent.glassModalEnvironment(
            colorScheme: colorScheme, layoutDirection: layoutDirection, locale: locale,
            dynamicTypeSize: dynamicTypeSize, rendering: rendering
        )
    }

    @ViewBuilder
    private var overlayContent: some View {
        switch style {
        case .alert:
            GlassAlertOverlay(
                header: GlassAlertTitle(title: title, message: message, hasMessage: hasMessage),
                actions: actions, addsOKButton: true, dismissesOnBackgroundTap: false
            )
        case .dialog(let visibility):
            // `.automatic` shows the title when there's a message, as the system dialog does on iPhone.
            let showsTitle = visibility == .visible || (visibility == .automatic && hasMessage)
            GlassDialogOverlay(
                title: showsTitle ? title : nil, actions: actions, message: message, hasMessage: hasMessage
            )
        }
    }
}

// MARK: - Presenter

/// What the open alert or dialog shares with its buttons and fields.
@MainActor
final class GlassModalModel: ObservableObject {
    /// Animated by the overlay on open and by the presenter on close.
    @Published var isShown = false
    /// Closes it and sets the binding to false.
    var dismiss: () -> Void = {}
    /// The cancel button's action: run by the escape gesture and, for dialogs, a tap outside.
    var cancelAction: (() -> Void)?
    private var hasFocusedField = false

    /// `true` for the first field only, which then takes the keyboard.
    func claimAutofocus() -> Bool {
        defer { hasFocusedField = true }
        return !hasFocusedField
    }

    func cancel() {
        let action = cancelAction
        dismiss()
        action?()
    }
}

struct GlassModalRoot<Overlay: View>: View {
    @ObservedObject var model: GlassModalModel
    let overlay: Overlay

    var body: some View {
        overlay.environmentObject(model)
    }
}

/// Sits behind the view with the modifier: finds its window and adds, updates and removes the overlay.
struct GlassModalPresenter<Overlay: View>: UIViewRepresentable {
    @Binding var isPresented: Bool
    let colorScheme: ColorScheme
    let overlay: Overlay

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        let binding = $isPresented
        context.coordinator.setPresented = { binding.wrappedValue = $0 }
        context.coordinator.update(
            anchor: uiView, isPresented: isPresented, overlay: overlay, colorScheme: colorScheme
        )
    }

    static func dismantleUIView(_ uiView: UIView, coordinator: Coordinator) {
        coordinator.removeNow()
    }

    @MainActor
    final class Coordinator {
        var setPresented: (Bool) -> Void = { _ in }
        private var host: UIHostingController<GlassModalRoot<Overlay>>?
        private var model: GlassModalModel?
        private var isClosing = false
        /// Bumped by every close, so a stale removal timer does nothing.
        private var closeCount = 0
        private var isWaitingForWindow = false

        func update(anchor: UIView, isPresented: Bool, overlay: Overlay, colorScheme: ColorScheme) {
            guard isPresented else {
                close()
                return
            }
            // Presented again while the last one fades: replace it at once.
            if isClosing { removeNow() }
            let style: UIUserInterfaceStyle = colorScheme == .dark ? .dark : .light
            if let host, let model {
                // While closing, the old content stays (the data behind it may already be gone).
                host.rootView = GlassModalRoot(model: model, overlay: overlay)
                host.overrideUserInterfaceStyle = style
                return
            }
            guard let window = anchor.window else {
                // Presented before the view is in a window (e.g. on launch): try again next turn.
                guard !isWaitingForWindow else { return }
                isWaitingForWindow = true
                DispatchQueue.main.async { [weak self, weak anchor] in
                    guard let self, let anchor else { return }
                    self.isWaitingForWindow = false
                    if anchor.window != nil {
                        self.update(anchor: anchor, isPresented: true, overlay: overlay, colorScheme: colorScheme)
                    }
                }
                return
            }
            present(in: window, overlay: overlay, style: style)
        }

        private func present(in window: UIWindow, overlay: Overlay, style: UIUserInterfaceStyle) {
            let model = GlassModalModel()
            model.dismiss = { [weak self] in
                self?.close()
                self?.setPresented(false)
            }
            // The keyboard of the screen below goes, as it does for a system alert.
            window.endEditing(true)
            let host = UIHostingController(rootView: GlassModalRoot(model: model, overlay: overlay))
            host.view.backgroundColor = .clear
            host.view.frame = window.bounds
            host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            host.overrideUserInterfaceStyle = style
            // VoiceOver stays inside the alert.
            host.view.accessibilityViewIsModal = true
            window.addSubview(host.view)
            self.host = host
            self.model = model
            GlassTouchTracker.shared.installIfNeeded()
        }

        /// Animates out, then removes the overlay.
        func close() {
            guard let model, let host, !isClosing else { return }
            isClosing = true
            closeCount += 1
            let count = closeCount
            host.view.isUserInteractionEnabled = false
            host.view.endEditing(true)
            withAnimation(LiquidGlassAlertLook.closeAnimation) { model.isShown = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + LiquidGlassAlertLook.closeDuration) { [weak self] in
                guard let self, self.isClosing, self.closeCount == count else { return }
                self.removeNow()
            }
        }

        func removeNow() {
            let wasShown = host != nil
            host?.view.removeFromSuperview()
            host = nil
            model = nil
            isClosing = false
            if wasShown {
                // VoiceOver goes back to the screen.
                UIAccessibility.post(notification: .screenChanged, argument: nil)
            }
        }
    }
}
