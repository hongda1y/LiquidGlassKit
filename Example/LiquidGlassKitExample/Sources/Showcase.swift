// Showcase.swift — the pieces every screen shares: the colourful wallpaper glass needs to show,
// the scrolling page, and a titled section.

import LiquidGlassKit
import SwiftUI

/// Soft colour spots on the background, so the glass has something to blur and tint.
struct Wallpaper: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            Color(uiColor: .systemBackground)
            spot(.orange, size: 420, x: -140, y: -300)
            spot(.blue, size: 480, x: 160, y: -80)
            spot(.pink, size: 400, x: -120, y: 240)
            spot(.mint, size: 360, x: 150, y: 420)
        }
        .drawingGroup()
        .ignoresSafeArea()
    }

    private func spot(_ color: Color, size: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        RadialGradient(
            colors: [color.opacity(colorScheme == .dark ? 0.55 : 0.7), color.opacity(0)],
            center: .center, startRadius: 0, endRadius: size / 2
        )
        .frame(width: size, height: size)
        .offset(x: x, y: y)
    }
}

/// A scrolling page of sections over the wallpaper, with the renderer badge at the top.
struct ShowcasePage<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                RendererBadge()
                content()
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .background(Wallpaper())
        .navigationTitle(title)
    }
}

/// A section: a small caption, then its content.
struct ShowcaseSection<Content: View>: View {
    let title: String
    var caption: String?
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.caption.weight(.semibold))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                if let caption {
                    Text(caption)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.leading, 4)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Which glass is drawing, and a switch to the kit's own glass on iOS 26.
struct RendererBadge: View {
    @EnvironmentObject private var settings: ExampleSettings

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isCustom ? "wand.and.stars" : "apple.logo")
                .font(.subheadline.weight(.semibold))
            VStack(alignment: .leading, spacing: 1) {
                Text(isCustom ? "LiquidGlassKit glass" : "System Liquid Glass")
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if ExampleSettings.systemGlassAvailable {
                Toggle("Kit glass", isOn: $settings.usesCustomGlass.animation(.easeInOut(duration: 0.25)))
                    .labelsHidden()
                    .liquidGlassToggleStyle()
                    .accessibilityLabel("Use LiquidGlassKit's glass")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var isCustom: Bool { settings.usesCustomGlass || !ExampleSettings.systemGlassAvailable }

    private var detail: String {
        let version = UIDevice.current.systemVersion
        if !ExampleSettings.systemGlassAvailable { return "iOS \(version) · drawn by the kit" }
        return isCustom ? "iOS \(version) · the iOS 16–25 look" : "iOS \(version) · native SwiftUI"
    }
}

/// A round glass icon button.
struct GlassIconButton: View {
    let systemImage: String
    var glass: LiquidGlass = .regular.interactive()
    var tint: Color = .primary

    var body: some View {
        Button {} label: {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 56, height: 56)
        }
        .buttonStyle(.liquidGlassEffect(glass, in: Circle()))
    }
}
