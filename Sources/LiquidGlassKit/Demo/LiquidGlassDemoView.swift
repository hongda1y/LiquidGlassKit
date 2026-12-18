// LiquidGlassDemoView.swift — a playground screen for trying the glass on a busy, scrolling background.

import SwiftUI

/// Every glass variant over colourful scrolling content, with a switch between custom and system glass.
///
/// On the iOS 26 simulator pick "Custom" to see what iOS 16–25 users get.
public struct LiquidGlassDemoView: View {
    @State private var rendering: LiquidGlassRendering = .custom
    @State private var showsBadge = true
    @State private var selectedTab = 0
    @State private var searchText = ""
    @State private var isSearching = false
    @State private var autoFocusSearch = false
    @State private var isBarMinimized = false
    @State private var areActionsTogether = false
    @State private var areActionsExpanded = false
    @State private var showsSheet = false
    @State private var leaveFilter = 0
    @State private var isRemindersOn = true
    @State private var workHours = 8.0
    @Namespace private var glassNamespace

    public init() {}

    public var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                LazyVStack(spacing: 24) {
                    controls
                    buttonRow
                    glassButtons
                    DemoAlerts()
                    lensControls
                    glassContainer
                    glassCard
                    ForEach(filteredRows, id: \.self) { index in
                        DemoRow(index: index)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 120)
            }
            .background(DemoBackground().drawingGroup().ignoresSafeArea())
            LiquidGlassScrollEdge(height: LiquidGlassTabBarLayout.barHeight + 36)
            tabBar
        }
        .liquidGlassRendering(rendering)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Picker("Renderer", selection: $rendering) {
                Text("Custom").tag(LiquidGlassRendering.custom)
                Text("System (iOS 26)").tag(LiquidGlassRendering.automatic)
            }
            .pickerStyle(.segmented)
            VStack(spacing: 4) {
                Toggle("Show badge (materialize)", isOn: $showsBadge.animation(.spring(response: 0.4)))
                Divider()
                Toggle("Auto-focus search", isOn: $autoFocusSearch)
                Toggle(
                    "Minimize tab bar",
                    isOn: $isBarMinimized.animation(.spring(response: 0.4, dampingFraction: 0.78))
                )
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            Button("Show glass sheet") { showsSheet = true }
                .liquidGlassButtonStyle()
                .sheet(isPresented: $showsSheet) {
                    DemoSheet()
                        .presentationDetents([.medium, .large])
                        .liquidGlassSheetBackground()
                        .liquidGlassRendering(rendering)
                }
            if showsBadge {
                Label("Clocked in · 08:02", systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .liquidGlassEffect(.regular.tint(.green))
                    .transition(.liquidGlassMaterialize)
            }
        }
        .padding(.top, 16)
    }

    private var buttonRow: some View {
        HStack(spacing: 16) {
            DemoCircleButton(icon: "plus", glass: .regular.interactive())
            DemoCircleButton(icon: "camera.fill", glass: .clear.interactive())
            DemoCircleButton(icon: "paperplane.fill", glass: .regular.tint(.blue).interactive())
            DemoCircleButton(icon: "trash.fill", glass: .regular.tint(.red).interactive())
        }
    }

    /// `.liquidGlassButtonStyle`: system glass buttons on iOS 26 ("System"), the custom ones below it.
    private var glassButtons: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Button("Cancel") {}
                    .liquidGlassButtonStyle()
                Button("Done") {}
                    .liquidGlassButtonStyle(.prominent)
                Button {} label: {
                    Image(systemName: "xmark")
                }
                .liquidGlassButtonStyle(shape: .circle)
                .accessibilityLabel("Close")
                Spacer(minLength: 0)
                demoMenu
            }
            HStack(spacing: 12) {
                Button("Small") {}
                    .controlSize(.small)
                    .liquidGlassButtonStyle()
                Button("Disabled") {}
                    .liquidGlassButtonStyle(.prominent)
                    .disabled(true)
                Button("Reject") {}
                    .liquidGlassButtonStyle(.prominent)
                    .tint(.red)
            }
            Button {} label: {
                Label("Clock in", systemImage: "clock.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .liquidGlassButtonStyle(.prominent)
            .tint(.green)
        }
    }

    /// Segmented control, switch and slider: their thumb or knob turns into a clear lens while pressed.
    private var lensControls: some View {
        VStack(spacing: 18) {
            LiquidGlassSegmentedControl(selection: $leaveFilter, segments: [
                LiquidGlassSegment(id: 0, title: "Pending"),
                LiquidGlassSegment(id: 1, title: "Approved"),
                LiquidGlassSegment(id: 2, title: "Rejected")
            ])
            Toggle("Clock-in reminders", isOn: $isRemindersOn)
                .liquidGlassToggleStyle()
            VStack(alignment: .leading, spacing: 6) {
                Text("Working hours: \(workHours, specifier: "%.1f")")
                    .font(.subheadline)
                LiquidGlassSlider(value: $workHours, in: 0...12, step: 0.5)
                    .tint(.orange)
            }
        }
        .padding(16)
        .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    /// `LiquidGlassMenu`: the button's glass grows into the menu and shrinks back into it.
    private var demoMenu: some View {
        LiquidGlassMenu {
            Button {} label: { Label("Edit", systemImage: "pencil") }
            Button {} label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button {} label: { Label("Share", systemImage: "square.and.arrow.up") }
            Divider().padding(.vertical, 4)
            Button(role: .destructive) {} label: { Label("Delete", systemImage: "trash") }
        } label: {
            Image(systemName: "ellipsis")
                .frame(width: 24, height: 24)
        }
        .liquidGlassButtonStyle(shape: .circle)
        .accessibilityLabel("More")
    }

    /// `LiquidGlassContainer`: close glass blends into one shape; a union joins glass into one piece.
    private var glassContainer: some View {
        VStack(spacing: 16) {
            Toggle(
                "Move together (container blend)",
                isOn: $areActionsTogether.animation(.spring(response: 0.55, dampingFraction: 0.75))
            )
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            LiquidGlassContainer(spacing: 24) {
                HStack(spacing: areActionsTogether ? 4 : 64) {
                    DemoCircleButton(icon: "pencil", glass: .regular.interactive())
                    DemoCircleButton(icon: "square.and.arrow.up", glass: .regular.interactive())
                    DemoCircleButton(icon: "heart.fill", glass: .regular.tint(.pink).interactive())
                }
            }
            morphingActions
            LiquidGlassContainer {
                HStack(spacing: 6) {
                    ForEach(["bold", "italic", "underline"], id: \.self) { icon in
                        Image(systemName: icon)
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .liquidGlassEffect(.regular, in: Circle())
                            .liquidGlassEffectUnion(id: "format", namespace: glassNamespace)
                    }
                }
            }
        }
    }

    /// `liquidGlassEffectID`: the actions' glass grows out of the + button and flows back into it.
    private var morphingActions: some View {
        LiquidGlassContainer(spacing: 20) {
            HStack(spacing: 12) {
                Button {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) { areActionsExpanded.toggle() }
                } label: {
                    Image(systemName: areActionsExpanded ? "xmark" : "plus")
                        .font(.system(size: 20, weight: .semibold))
                        .frame(width: 32, height: 32)
                }
                .liquidGlassButtonStyle(.prominent, shape: .circle)
                .liquidGlassEffectID("toggle", in: glassNamespace)
                .accessibilityLabel(areActionsExpanded ? "Close actions" : "Show actions")
                if areActionsExpanded {
                    ForEach(["camera.fill", "photo.fill", "doc.fill"], id: \.self) { icon in
                        Button {} label: {
                            Image(systemName: icon)
                                .font(.system(size: 18, weight: .semibold))
                                .frame(width: 32, height: 32)
                        }
                        .liquidGlassButtonStyle(shape: .circle)
                        .liquidGlassEffectID(icon, in: glassNamespace)
                        .transition(.opacity.combined(with: .scale(scale: 0.6)))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var glassCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Leave balance").font(.headline)
            Text("12 days annual · 4 days sick").font(.subheadline).foregroundStyle(.secondary)
            Button("Request leave") {}
                .font(.subheadline.weight(.semibold))
                .liquidGlassButtonStyle(.prominent)
                .tint(.indigo)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    /// Rows whose title matches the search text (all rows when it's empty).
    private var filteredRows: [Int] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return Array(0..<12) }
        return (0..<12).filter { "Attendance record \($0 + 1)".localizedCaseInsensitiveContains(query) }
    }

    private var tabBar: some View {
        LiquidGlassTabBar(
            selection: $selectedTab,
            items: [
                LiquidGlassTabItem(id: 0, title: "Home", systemImage: "house.fill"),
                LiquidGlassTabItem(id: 1, title: "Clock In", systemImage: "clock.fill"),
                LiquidGlassTabItem(id: 2, title: "Leave", systemImage: "calendar"),
                LiquidGlassTabItem(id: 3, title: "Profile", systemImage: "person.fill")
            ],
            search: LiquidGlassTabSearch(
                text: $searchText,
                isPresented: $isSearching,
                prompt: "Search records",
                autoFocus: autoFocusSearch
            ),
            isMinimized: $isBarMinimized
        )
        .padding(.bottom, 8)
    }
}

// MARK: - Demo pieces

/// Glass alerts and the confirmation dialog: the alert grows in, the dialog rises from the bottom.
/// Also the context menu: a card that is a button (a long press must not count as a tap).
private struct DemoAlerts: View {
    @State private var showsAlert = false
    @State private var showsFieldAlert = false
    @State private var showsDialog = false
    @State private var showsLongPair = false
    @State private var showsThree = false
    @State private var cardTaps = 0
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button("Alert") { showsAlert = true }
                    .liquidGlassButtonStyle()
                Button("Text field") { showsFieldAlert = true }
                    .liquidGlassButtonStyle()
                Button("Dialog") { showsDialog = true }
                    .liquidGlassButtonStyle()
                Spacer(minLength: 0)
            }
            // Long action titles: two that don't fit side by side, and four with one too long for a row.
            HStack(spacing: 12) {
                Button("2 long") { showsLongPair = true }
                    .liquidGlassButtonStyle()
                Button("4 actions") { showsThree = true }
                    .liquidGlassButtonStyle()
                Spacer(minLength: 0)
            }
            contextMenuCard
        }
        .liquidGlassAlert("Unsaved Changes", isPresented: $showsLongPair) {
            Button("Keep Editing Request", role: .cancel) {}
            Button("Discard All Changes", role: .destructive) {}
        } message: {
            Text("You have unsaved changes. What would you like to do?")
        }
        .liquidGlassAlert("Submit Leave Request?", isPresented: $showsThree) {
            Button("Send to My Manager and the HR Department for Approval") {}
            Button("Save as Draft") {}
            Button("Cancel", role: .cancel) {}
            Button("Discard", role: .destructive) {}
        } message: {
            Text("Choose what to do with this request.")
        }
        .liquidGlassAlert("Delete Leave Request?", isPresented: $showsAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {}
        } message: {
            Text("Your manager will no longer see it. This can't be undone.")
        }
        .liquidGlassAlert("Rename Task", isPresented: $showsFieldAlert) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save") {}
        } message: {
            Text("Enter a new name for this task.")
        }
        .liquidGlassConfirmationDialog("Attach", isPresented: $showsDialog, titleVisibility: .visible) {
            Button {} label: { Label("Photo", systemImage: "photo") }
            Button {} label: { Label("Document", systemImage: "doc.fill") }
            Button("Remove Attachment", role: .destructive) {}
        } message: {
            Text("Choose what to attach to the message.")
        }
    }
}

private extension DemoAlerts {
    var contextMenuCard: some View {
        Button { cardTaps += 1 } label: {
            HStack(spacing: 12) {
                Image(systemName: "doc.text.fill")
                    .font(.title2)
                    .foregroundStyle(.blue)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Annual leave · 3 days")
                        .font(.headline)
                    Text("Long-press for actions · tapped \(cardTaps)×")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemGroupedBackground))
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .liquidGlassContextMenu {
            Button {} label: { Label("Edit", systemImage: "pencil") }
            Button {} label: { Label("Duplicate", systemImage: "plus.square.on.square") }
            Button {} label: { Label("Share", systemImage: "square.and.arrow.up") }
            Divider()
            Button(role: .destructive) {} label: { Label("Cancel Request", systemImage: "trash") }
        }
    }
}

private struct DemoCircleButton: View {
    let icon: String
    let glass: LiquidGlass

    var body: some View {
        Button {} label: {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .semibold))
                .frame(width: 56, height: 56)
                .foregroundStyle(glass.tintColor == nil ? Color.primary : Color.white)
        }
        .buttonStyle(.plain)
        .liquidGlassEffect(glass, in: Circle())
    }
}

/// Drag it from half height to full: the floating glass grows flush and opaque.
private struct DemoSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(0..<20, id: \.self) { index in
                Text("Leave request \(index + 1)")
                    .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .navigationTitle("Glass sheet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }
}

private struct DemoRow: View {
    let index: Int

    private var color: Color {
        [Color.orange, .pink, .purple, .blue, .teal, .green][index % 6]
    }

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(color.gradient)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text("Attendance record \(index + 1)").font(.headline)
                Text("Scroll under the tab bar to see the glass").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct DemoBackground: View {
    var body: some View {
        // Soft colour spots from radial gradients: no live blur, so the page opens quickly.
        ZStack {
            Color(uiColor: .systemBackground)
            spot(.orange, opacity: 0.75, size: 340, xOffset: -120, yOffset: -260)
            spot(.blue, opacity: 0.65, size: 400, xOffset: 140, yOffset: -60)
            spot(.pink, opacity: 0.65, size: 320, xOffset: -100, yOffset: 220)
        }
    }

    private func spot(_ color: Color, opacity: Double, size: CGFloat, xOffset: CGFloat, yOffset: CGFloat) -> some View {
        RadialGradient(
            colors: [color.opacity(opacity), color.opacity(0)],
            center: .center,
            startRadius: 0,
            endRadius: size / 2
        )
        .frame(width: size, height: size)
        .offset(x: xOffset, y: yOffset)
    }
}

#Preview("Light") {
    LiquidGlassDemoView()
}

#Preview("Dark") {
    LiquidGlassDemoView()
        .preferredColorScheme(.dark)
}
