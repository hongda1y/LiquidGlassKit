// SettingsScreen.swift — the iOS 26 inset grouped list, a pushed screen (glass back button, toolbar
// buttons, safe-area bar) and the zoom transition; plus the app's own settings.

import LiquidGlassKit
import SwiftUI

struct SettingsScreen: View {
    @EnvironmentObject private var settings: ExampleSettings
    @State private var wifi = true
    @State private var bluetooth = true
    @State private var showsNew = false
    @Namespace private var zoom

    var body: some View {
        List {
            LiquidGlassSection(adjustsRows: false) {
                profile
            }
            LiquidGlassSection {
                Toggle(isOn: $settings.usesCustomGlass) {
                    SettingRow(icon: "wand.and.stars", color: .purple, title: "Use the kit's glass")
                }
                .liquidGlassToggleStyle()
                .disabled(!ExampleSettings.systemGlassAvailable)
                Picker(selection: $settings.appearance) {
                    ForEach(ExampleAppearance.allCases) { Text($0.title).tag($0) }
                } label: {
                    SettingRow(icon: "circle.lefthalf.filled", color: .gray, title: "Appearance")
                }
            } header: {
                Text("Example")
            } footer: {
                Text(ExampleSettings.systemGlassAvailable
                     ? "On iOS 26 the kit uses the system's Liquid Glass. Turn this on to see what iOS 16–25 users get."
                     : "Below iOS 26 the kit draws all of its glass itself.")
            }
            LiquidGlassSection {
                Toggle(isOn: $wifi) { SettingRow(icon: "wifi", color: .blue, title: "Wi-Fi") }
                    .liquidGlassToggleStyle()
                Toggle(isOn: $bluetooth) { SettingRow(icon: "dot.radiowaves.left.and.right", color: .blue, title: "Bluetooth") }
                    .liquidGlassToggleStyle()
                NavigationLink { DetailScreen() } label: {
                    SettingRow(icon: "bell.badge.fill", color: .red, title: "Notifications")
                }
                NavigationLink { DetailScreen() } label: {
                    SettingRow(icon: "hourglass", color: .indigo, title: "Screen Time")
                }
            } header: {
                Text("General")
            }
            if let repository = URL(string: "https://github.com/hongda1y/LiquidGlassKit") {
                LiquidGlassSection {
                    Link(destination: repository) {
                        SettingRow(icon: "chevron.left.forwardslash.chevron.right", color: .black, title: "LiquidGlassKit on GitHub")
                    }
                } header: {
                    Text("About")
                }
            }
        }
        .liquidGlassListStyle()
        .scrollContentBackground(.hidden)
        .background(Wallpaper())
        .navigationTitle("Settings")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showsNew = true } label: { Image(systemName: "plus") }
                    .liquidGlassToolbarButton(shape: .circle)
                    .liquidGlassTransitionSource(id: "new", in: zoom)
                    .accessibilityLabel("New profile")
            }
        }
        .sheet(isPresented: $showsNew) {
            NewProfileScreen()
                .liquidGlassZoomTransition(sourceID: "new", in: zoom)
        }
    }

    private var profile: some View {
        HStack(spacing: 14) {
            Circle()
                .fill(LinearGradient(colors: [.blue, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 58, height: 58)
                .overlay(Text("AL").font(.title3.weight(.semibold)).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 2) {
                Text("Alex Lee").font(.title3.weight(.semibold))
                Text("Apple Account, iCloud+").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 10)
    }
}

struct SettingRow: View {
    let icon: String
    let color: Color
    let title: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(color))
            Text(title)
        }
    }
}

/// A pushed screen: glass back button, glass toolbar buttons and a bar pinned to the bottom.
struct DetailScreen: View {
    @State private var allows = true
    @State private var preview = 1

    var body: some View {
        List {
            LiquidGlassSection {
                Toggle("Allow Notifications", isOn: $allows)
                    .liquidGlassToggleStyle()
                Picker("Show Previews", selection: $preview) {
                    Text("Always").tag(0)
                    Text("When Unlocked").tag(1)
                    Text("Never").tag(2)
                }
            }
            LiquidGlassSection(header: Text("Recent")) {
                ForEach(["Delivery arriving today", "Your weekly report is ready", "New sign-in on iPad", "Backup complete"], id: \.self) { text in
                    Text(text)
                }
            }
        }
        .liquidGlassListStyle()
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") {}
                    .liquidGlassToolbarButton()
            }
        }
        .liquidGlassSafeAreaBar(edge: .bottom) {
            Button {} label: {
                Text("Mark All as Read")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            .liquidGlassButtonStyle(.prominent)
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
    }
}

/// Opens with the zoom transition from the + button (iOS 18+).
struct NewProfileScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
            }
            .navigationTitle("New Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .liquidGlassToolbarButton()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { dismiss() }
                        .liquidGlassToolbarButton(.prominent)
                }
            }
        }
    }
}

/// The search tab: every component, filtered.
struct SearchScreen: View {
    let query: String

    private static let components = [
        ("Glass effect", "drop.fill"), ("Glass buttons", "button.horizontal"), ("Container & union", "square.on.square"),
        ("Morphing", "circle.hexagongrid"), ("Tab view", "dock.rectangle"), ("Menu", "ellipsis.circle"),
        ("Context menu", "hand.tap"), ("Alerts", "exclamationmark.bubble"), ("Confirmation dialog", "list.bullet.rectangle"),
        ("Sheet", "rectangle.bottomhalf.filled"), ("Segmented control", "rectangle.split.3x1"), ("Switch", "switch.2"),
        ("Slider", "slider.horizontal.below.rectangle"), ("Navigation bar", "chevron.backward.circle"),
        ("Inset grouped list", "list.bullet"), ("Safe-area bar", "rectangle.bottomthird.inset.filled"),
        ("Zoom transition", "arrow.up.left.and.arrow.down.right")
    ]

    private var results: [(String, String)] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return Self.components }
        return Self.components.filter { $0.0.localizedCaseInsensitiveContains(text) }
    }

    var body: some View {
        List {
            LiquidGlassSection(header: Text(query.isEmpty ? "All components" : "Results")) {
                ForEach(results, id: \.0) { item in
                    Label(item.0, systemImage: item.1)
                }
            }
        }
        .liquidGlassListStyle()
        .scrollContentBackground(.hidden)
        .background(Wallpaper())
        .navigationTitle("Search")
    }
}
