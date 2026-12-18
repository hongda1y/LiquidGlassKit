// OverlaysScreen.swift — what opens over the screen: menu, context menu, alerts, confirmation dialog,
// sheet.

import LiquidGlassKit
import SwiftUI

struct OverlaysScreen: View {
    @State private var showsAlert = false
    @State private var showsTitleOnly = false
    @State private var showsRename = false
    @State private var showsLongActions = false
    @State private var showsProgress = false
    @State private var showsDialog = false
    @State private var showsSheet = false
    @State private var name = "Holiday photos"

    var body: some View {
        ShowcasePage(title: "Overlays") {
            menus
            contextMenus
            alerts
            dialogAndSheet
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                sortMenu
            }
        }
        .liquidGlassAlert("Delete Album?", isPresented: $showsAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) {}
        } message: {
            Text("The 24 photos in it stay in your library.")
        }
        .liquidGlassAlert("Sign out of all devices?", isPresented: $showsTitleOnly) {
            Button("Cancel", role: .cancel) {}
            Button("Sign Out", role: .destructive) {}
        }
        .liquidGlassAlert("Rename Album", isPresented: $showsRename) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save") {}
        } message: {
            Text("Enter a new name for this album.")
        }
        .liquidGlassAlert("Unsent Changes", isPresented: $showsLongActions) {
            Button("Send to Everyone in the Shared Album Now") {}
            Button("Save as Draft") {}
            Button("Discard", role: .destructive) {}
            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("A long title shrinks to fit on one line.")
        }
        .liquidGlassAlert(isPresented: $showsProgress) {
            HStack(spacing: 14) {
                ProgressView()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Uploading…").font(.headline)
                    Text("3 of 24 photos").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        } actions: {
            Button("Cancel", role: .cancel) {}
        }
        .liquidGlassConfirmationDialog("Add to Album", isPresented: $showsDialog, titleVisibility: .visible) {
            Button {} label: { Label("Take Photo", systemImage: "camera") }
            Button {} label: { Label("Choose from Library", systemImage: "photo.on.rectangle") }
            Button {} label: { Label("Import File", systemImage: "folder") }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Photos you add are shared with everyone in the album.")
        }
        .sheet(isPresented: $showsSheet) {
            ExampleSheet()
                .presentationDetents([.medium, .large])
                .liquidGlassSheetBackground()
        }
    }

    // MARK: Menus

    private var sortMenu: some View {
        LiquidGlassMenu {
            Button {} label: { Label("Date", systemImage: "calendar") }
            Button {} label: { Label("Name", systemImage: "textformat") }
            Button {} label: { Label("Size", systemImage: "internaldrive") }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
        }
        .liquidGlassToolbarButton(shape: .circle)
        .accessibilityLabel("Sort")
    }

    private var menus: some View {
        ShowcaseSection(title: "Menu", caption: "The button's glass grows into the menu") {
            HStack(spacing: 14) {
                LiquidGlassMenu {
                    Button {} label: { Label("Edit", systemImage: "pencil") }
                    Button {} label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    Button {} label: { Label("Share", systemImage: "square.and.arrow.up") }
                    Divider()
                    Button(role: .destructive) {} label: { Label("Delete", systemImage: "trash") }
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle")
                }
                .liquidGlassButtonStyle()
                Spacer()
                LiquidGlassMenu {
                    Button {} label: { Label("New Album", systemImage: "rectangle.stack.badge.plus") }
                    Button {} label: { Label("New Folder", systemImage: "folder.badge.plus") }
                } label: {
                    Image(systemName: "plus").frame(width: 24, height: 24)
                }
                .liquidGlassButtonStyle(.prominent, shape: .circle)
                .accessibilityLabel("New")
            }
        }
    }

    private var contextMenus: some View {
        ShowcaseSection(title: "Context menu", caption: "Long-press a card") {
            VStack(spacing: 12) {
                ForEach(ExampleAlbum.samples) { album in
                    AlbumCard(album: album)
                        .liquidGlassContextMenu {
                            Button {} label: { Label("Share", systemImage: "square.and.arrow.up") }
                            Button {} label: { Label("Rename", systemImage: "pencil") }
                            Button {} label: { Label("Add to Favourites", systemImage: "heart") }
                            Divider()
                            Button(role: .destructive) {} label: { Label("Delete Album", systemImage: "trash") }
                        }
                }
            }
        }
    }

    // MARK: Alerts, dialog, sheet

    private var alerts: some View {
        ShowcaseSection(title: "Alerts", caption: "The system alert on iOS 26, the kit's glass card below") {
            FlowButtons(items: [
                ("Destructive", { showsAlert = true }),
                ("Title only", { showsTitleOnly = true }),
                ("Text field", { showsRename = true }),
                ("Long actions", { showsLongActions = true }),
                ("Custom content", { showsProgress = true })
            ])
        }
    }

    private var dialogAndSheet: some View {
        ShowcaseSection(title: "Dialog and sheet") {
            HStack(spacing: 12) {
                Button("Confirmation dialog") { showsDialog = true }
                    .liquidGlassButtonStyle()
                Button("Glass sheet") { showsSheet = true }
                    .liquidGlassButtonStyle()
                Spacer(minLength: 0)
            }
        }
    }
}

/// Buttons that wrap onto new rows.
private struct FlowButtons: View {
    let items: [(String, () -> Void)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(stride(from: 0, to: items.count, by: 3)), id: \.self) { start in
                HStack(spacing: 10) {
                    ForEach(start..<min(start + 3, items.count), id: \.self) { index in
                        Button(items[index].0, action: items[index].1)
                            .liquidGlassButtonStyle()
                    }
                }
            }
        }
    }
}

// MARK: - Sample content

struct ExampleAlbum: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
    let colors: [Color]
    let icon: String

    static let samples = [
        ExampleAlbum(title: "Summer Trip", detail: "128 photos · Shared", colors: [.orange, .pink], icon: "sun.max.fill"),
        ExampleAlbum(title: "City Walks", detail: "64 photos", colors: [.blue, .purple], icon: "building.2.fill"),
        ExampleAlbum(title: "Garden", detail: "31 photos", colors: [.green, .mint], icon: "leaf.fill")
    ]
}

struct AlbumCard: View {
    let album: ExampleAlbum

    var body: some View {
        HStack(spacing: 14) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: album.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 52, height: 52)
                .overlay(Image(systemName: album.icon).font(.title3).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 3) {
                Text(album.title).font(.headline)
                Text(album.detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A partial-height sheet floating as glass (iOS 16.4–25), the system sheet on iOS 26.
struct ExampleSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(ExampleAlbum.samples) { album in
                Label(album.title, systemImage: album.icon)
                    .listRowBackground(Color.clear)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .navigationTitle("Albums")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .liquidGlassToolbarButton()
                }
            }
        }
    }
}
