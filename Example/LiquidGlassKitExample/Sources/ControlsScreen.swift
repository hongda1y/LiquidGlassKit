// ControlsScreen.swift — glass buttons and the lens controls (segmented control, switch, slider).

import LiquidGlassKit
import SwiftUI

struct ControlsScreen: View {
    @State private var range = Range.week
    @State private var view = ViewMode.list
    @State private var notifications = true
    @State private var lowPower = false
    @State private var brightness = 0.6
    @State private var volume = 4.0

    enum Range: Hashable { case day, week, month, year }
    enum ViewMode: Hashable, CaseIterable { case list, grid, map }

    var body: some View {
        ShowcasePage(title: "Controls") {
            buttons
            sizes
            segmented
            toggles
            sliders
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {} label: { Image(systemName: "plus") }
                    .liquidGlassToolbarButton(shape: .circle)
                    .accessibilityLabel("Add")
            }
        }
    }

    private var buttons: some View {
        ShowcaseSection(title: "Buttons", caption: ".liquidGlassButtonStyle() and (.prominent) — the system's .glass / .glassProminent on iOS 26") {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    Button("Cancel") {}
                        .liquidGlassButtonStyle()
                    Button("Done") {}
                        .liquidGlassButtonStyle(.prominent)
                    Button {} label: { Image(systemName: "xmark") }
                        .liquidGlassButtonStyle(shape: .circle)
                        .accessibilityLabel("Close")
                    Spacer(minLength: 0)
                }
                HStack(spacing: 12) {
                    Button("Approve") {}
                        .liquidGlassButtonStyle(.prominent)
                        .tint(.green)
                    Button("Decline") {}
                        .liquidGlassButtonStyle(.prominent)
                        .tint(.red)
                    Button("Disabled") {}
                        .liquidGlassButtonStyle(.prominent)
                        .disabled(true)
                    Spacer(minLength: 0)
                }
                Button {} label: {
                    Label("Continue", systemImage: "arrow.right")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.large)
                .liquidGlassButtonStyle(.prominent)
                .tint(.indigo)
            }
        }
    }

    private var sizes: some View {
        ShowcaseSection(title: "Sizes", caption: "Follow controlSize") {
            HStack(spacing: 12) {
                Button("Mini") {}.controlSize(.mini).liquidGlassButtonStyle()
                Button("Small") {}.controlSize(.small).liquidGlassButtonStyle()
                Button("Regular") {}.controlSize(.regular).liquidGlassButtonStyle()
                Button("Large") {}.controlSize(.large).liquidGlassButtonStyle()
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var segmented: some View {
        ShowcaseSection(title: "Segmented control", caption: "The thumb turns into a lens that magnifies — drag it") {
            VStack(spacing: 14) {
                LiquidGlassSegmentedControl(selection: $range, segments: [
                    LiquidGlassSegment(id: Range.day, title: "Day"),
                    LiquidGlassSegment(id: Range.week, title: "Week"),
                    LiquidGlassSegment(id: Range.month, title: "Month"),
                    LiquidGlassSegment(id: Range.year, title: "Year")
                ])
                LiquidGlassSegmentedControl(selection: $view, segments: [
                    LiquidGlassSegment(id: ViewMode.list, title: "List", systemImage: "list.bullet"),
                    LiquidGlassSegment(id: ViewMode.grid, title: "Grid", systemImage: "square.grid.2x2"),
                    LiquidGlassSegment(id: ViewMode.map, title: "Map", systemImage: "map")
                ])
            }
        }
    }

    private var toggles: some View {
        ShowcaseSection(title: "Switches", caption: "The knob becomes a lens while pressed") {
            VStack(spacing: 4) {
                Toggle("Notifications", isOn: $notifications)
                    .liquidGlassToggleStyle()
                    .padding(.vertical, 8)
                Divider()
                Toggle("Low Power Mode", isOn: $lowPower)
                    .liquidGlassToggleStyle(onColor: .orange)
                    .padding(.vertical, 8)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private var sliders: some View {
        ShowcaseSection(title: "Sliders") {
            VStack(spacing: 18) {
                HStack(spacing: 12) {
                    Image(systemName: "sun.min.fill").foregroundStyle(.secondary)
                    LiquidGlassSlider(value: $brightness, in: 0...1)
                    Image(systemName: "sun.max.fill").foregroundStyle(.secondary)
                }
                HStack(spacing: 12) {
                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                    LiquidGlassSlider(value: $volume, in: 0...10, step: 1)
                        .tint(.orange)
                    Text("\(Int(volume))")
                        .font(.subheadline.monospacedDigit())
                        .frame(width: 24)
                }
            }
            .padding(18)
            .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }
}
