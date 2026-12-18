// GlassField.swift — the numbers behind blended glass in a container, kept pure so they can be unit tested.

import CoreGraphics
import Foundation

/// Blended glass is drawn from a "field": the glass shapes filled and blurred together, then cut at
/// half strength. Two shapes closer than about the blur's width join with a smooth bridge, like iOS 26
/// glass in a `GlassEffectContainer`; shapes far apart keep their own outline.
///
/// Near a straight edge the blurred field rises like a normal distribution: at `depth` points inside
/// the edge it is Φ(depth / σ). So "the band from the edge to `depth` inside" is the field between 0.5
/// and `level(atDepth:)`, which is how the rim and the edge glow follow the merged outline.
public enum GlassField {
    /// The field's cut-off: the glass outline.
    public static let edgeLevel: Double = 0.5

    /// The blur (σ) for a container's spacing. Two edges `gap` apart join when the field between them
    /// reaches 0.5, at gap ≈ 1.35 σ, so σ = spacing / 1.35 makes shapes start to join at `spacing`.
    /// Never below 3 pt, so touching shapes still blend smoothly.
    public static func blurRadius(forSpacing spacing: CGFloat) -> CGFloat {
        max(3, spacing / 1.35)
    }

    /// The field value `depth` points inside a straight edge, for blur `sigma`; capped below 1 so a
    /// band never covers the whole shape.
    public static func level(atDepth depth: CGFloat, sigma: CGFloat) -> Double {
        guard sigma > 0 else { return depth > 0 ? 0.999 : edgeLevel }
        let value = 0.5 * (1 + erf(Double(depth / sigma) / 2.0.squareRoot()))
        return min(0.999, max(edgeLevel, value))
    }

    /// The distance between two rectangles' edges (0 when they touch or overlap).
    public static func gap(_ first: CGRect, _ second: CGRect) -> CGFloat {
        let deltaX = max(0, max(first.minX - second.maxX, second.minX - first.maxX))
        let deltaY = max(0, max(first.minY - second.maxY, second.minY - first.maxY))
        return (deltaX * deltaX + deltaY * deltaY).squareRoot()
    }

    /// Groups rectangles that are within `spacing` of each other, directly or through others.
    /// Each group lists indices into `rects`, in order; groups are ordered by their first index.
    public static func clusters(_ rects: [CGRect], spacing: CGFloat) -> [[Int]] {
        var parent = Array(rects.indices)
        func root(_ index: Int) -> Int {
            var current = index
            while parent[current] != current {
                parent[current] = parent[parent[current]]
                current = parent[current]
            }
            return current
        }
        for first in rects.indices {
            for second in rects.indices where second > first && gap(rects[first], rects[second]) <= spacing {
                let firstRoot = root(first)
                let secondRoot = root(second)
                if firstRoot != secondRoot {
                    parent[max(firstRoot, secondRoot)] = min(firstRoot, secondRoot)
                }
            }
        }
        var groups: [Int: [Int]] = [:]
        for index in rects.indices {
            groups[root(index), default: []].append(index)
        }
        return groups.keys.sorted().compactMap { groups[$0] }
    }
}
