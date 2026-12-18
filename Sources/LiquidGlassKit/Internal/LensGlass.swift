// LensGlass.swift — the clear glass lens shared by the tab bar, segmented control, toggle and slider.

import SwiftUI

/// The iOS 26 lens: clear inside, a bright band just inside the edge, a sharp white rim and a soft
/// shadow. Drawn once into a bitmap, with no blur view, so it can follow a finger smoothly.
struct LensGlass: View {
    let isDark: Bool

    var body: some View {
        ZStack {
            Capsule().fill(Color.white.opacity(isDark ? 0.03 : 0.08))
            // Bright band just inside the edge, where a real lens bends the most light.
            Capsule()
                .stroke(Color.white.opacity(isDark ? 0.3 : 0.7), lineWidth: 8)
                .blur(radius: 3)
            // Sharp white rim, like the system lens (no colour fringe).
            Capsule()
                .stroke(Color.white.opacity(isDark ? 0.45 : 0.9), lineWidth: 1.5)
        }
        .clipShape(Capsule())
        .drawingGroup()
        .background(GlassShadow(shape: Capsule(), opacity: isDark ? 0.35 : 0.14, radius: 10))
    }
}

/// A solid capsule thumb or knob at rest: white in light mode, a lighter grey in dark mode, lifted by a
/// soft shadow.
struct LensThumb: View {
    let isDark: Bool

    var body: some View {
        Capsule()
            .fill(isDark ? Color(white: 0.42) : Color.white)
            .shadow(color: .black.opacity(isDark ? 0.3 : 0.14), radius: 3, x: 0, y: 1)
    }
}
