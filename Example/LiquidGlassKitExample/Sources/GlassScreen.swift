// GlassScreen.swift — the glass itself: variants and shapes, materialize, container blending, union
// and morphing (`glassEffectID`).

import LiquidGlassKit
import SwiftUI

struct GlassScreen: View {
    @State private var showsBadge = true
    @State private var areTogether = false
    @State private var isExpanded = false
    @Namespace private var glass

    var body: some View {
        ShowcasePage(title: "Liquid Glass") {
            variants
            shapes
            materialize
            blending
            morphing
            nowPlaying
        }
    }

    // MARK: Sections

    private var variants: some View {
        ShowcaseSection(title: "Variants", caption: ".regular, .clear, tinted, interactive — press them") {
            HStack(spacing: 14) {
                GlassIconButton(systemImage: "sun.max.fill", glass: .regular.interactive())
                GlassIconButton(systemImage: "camera.fill", glass: .clear.interactive())
                GlassIconButton(systemImage: "paperplane.fill", glass: .regular.tint(.blue).interactive(), tint: .white)
                GlassIconButton(systemImage: "heart.fill", glass: .regular.tint(.pink).interactive(), tint: .white)
                GlassIconButton(systemImage: "leaf.fill", glass: .regular.tint(.green).interactive(), tint: .white)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var shapes: some View {
        ShowcaseSection(title: "Any shape", caption: "Capsule by default, or any shape you pass") {
            HStack(spacing: 14) {
                Label("Capsule", systemImage: "capsule")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .liquidGlassEffect(.regular)
                Image(systemName: "circle")
                    .font(.title3.weight(.semibold))
                    .frame(width: 52, height: 52)
                    .liquidGlassEffect(.regular, in: Circle())
                Text("Rounded")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var materialize: some View {
        ShowcaseSection(title: "Materialize", caption: "Glass that grows in from a blur") {
            HStack {
                Toggle("Show badge", isOn: $showsBadge.animation(.spring(response: 0.4, dampingFraction: 0.8)))
                    .liquidGlassToggleStyle()
                    .fixedSize()
                Spacer()
                if showsBadge {
                    Label("Synced · just now", systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .liquidGlassEffect(.regular.tint(.green))
                        .transition(.liquidGlassMaterialize)
                }
            }
            .frame(height: 48)
        }
    }

    private var blending: some View {
        ShowcaseSection(title: "Container", caption: "Glass close together blends into one shape; a union joins it") {
            VStack(spacing: 18) {
                Toggle(
                    "Move together",
                    isOn: $areTogether.animation(.spring(response: 0.55, dampingFraction: 0.75))
                )
                .liquidGlassToggleStyle()
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                LiquidGlassContainer(spacing: 24) {
                    HStack(spacing: areTogether ? 4 : 56) {
                        GlassIconButton(systemImage: "pencil")
                        GlassIconButton(systemImage: "square.and.arrow.up")
                        GlassIconButton(systemImage: "trash", tint: .red)
                    }
                }
                LiquidGlassContainer {
                    HStack(spacing: 6) {
                        ForEach(["bold", "italic", "underline", "strikethrough"], id: \.self) { icon in
                            Image(systemName: icon)
                                .font(.system(size: 17, weight: .semibold))
                                .frame(width: 44, height: 44)
                                .liquidGlassEffect(.regular, in: Circle())
                                .liquidGlassEffectUnion(id: "format", namespace: glass)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var morphing: some View {
        ShowcaseSection(title: "Morphing", caption: "New glass grows out of the + and flows back into it") {
            LiquidGlassContainer(spacing: 20) {
                HStack(spacing: 12) {
                    Button {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.72)) { isExpanded.toggle() }
                    } label: {
                        Image(systemName: isExpanded ? "xmark" : "plus")
                            .font(.system(size: 20, weight: .semibold))
                            .frame(width: 32, height: 32)
                    }
                    .liquidGlassButtonStyle(.prominent, shape: .circle)
                    .liquidGlassEffectID("toggle", in: glass)
                    .accessibilityLabel(isExpanded ? "Close" : "More actions")
                    if isExpanded {
                        ForEach(["camera.fill", "photo.fill", "doc.fill", "mic.fill"], id: \.self) { icon in
                            Button {} label: {
                                Image(systemName: icon)
                                    .font(.system(size: 18, weight: .semibold))
                                    .frame(width: 32, height: 32)
                            }
                            .liquidGlassButtonStyle(shape: .circle)
                            .liquidGlassEffectID(icon, in: glass)
                            .transition(.opacity.combined(with: .scale(scale: 0.6)))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var nowPlaying: some View {
        ShowcaseSection(title: "Card") {
            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [.purple, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 56, height: 56)
                    .overlay(Image(systemName: "music.note").font(.title2).foregroundStyle(.white))
                VStack(alignment: .leading, spacing: 3) {
                    Text("Glass Morning").font(.headline)
                    Text("The Refractions").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Button {} label: {
                    Image(systemName: "play.fill").frame(width: 22, height: 22)
                }
                .liquidGlassButtonStyle(.prominent, shape: .circle)
                .tint(.purple)
                .accessibilityLabel("Play")
            }
            .padding(16)
            .liquidGlassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
    }
}
