// GlassSlots.swift — glass identity in a container: where new glass grows from and removed glass goes.

import CoreGraphics
import SwiftUI

/// How glass in a container appears and disappears, like iOS 26's `GlassEffectTransition`.
public enum LiquidGlassEffectTransition: Equatable, Sendable {
    /// Glass with a `liquidGlassEffectID` grows out of the nearest glass in the container, and flows
    /// back into it when removed. Glass with the same id in two places moves from one to the other.
    case matchedGeometry
    /// Grows in from its own centre and fades, without touching other glass.
    case materialize
    /// Appears and disappears at once.
    case identity
}

/// What the container tracks one piece of glass by: its `liquidGlassEffectID`, or else its place among
/// the glass without one.
enum GlassSlotKey: Hashable {
    case id(LiquidGlassUnionKey)
    case position(Int)
}

/// One piece of glass the container draws, present or on its way out.
///
/// Its animated values are stored relative to `anchor`, fixed when the slot is made. A slot SwiftUI's
/// animation hasn't seen yet counts as all zeros, which decodes to "at the anchor, not yet present":
/// that is how new glass starts at the glass it grows out of (or at its own centre).
struct GlassSlot {
    let key: GlassSlotKey
    let anchor: CGRect
    /// The latest values reported for it (the last ones, once it's removed).
    var item: ResolvedGlassItem
    /// Where it goes once removed: the glass it flows into, or a point at its own centre. `nil`: present.
    var removedTarget: CGRect?

    var isPresent: Bool { removedTarget == nil }
}

/// Keeps the container's slots in a fixed order across updates, so the animated values line up.
///
/// A reference type kept in `@State` and updated while the container's body is computed: updating
/// with the same glass again changes nothing, so repeated body calls are safe.
final class GlassSlotStore {
    /// Removed slots kept for their exit animation; past this many they are dropped (that one update
    /// shows the glass without animating).
    static let maxRemovedSlots = 8

    private(set) var slots: [GlassSlot] = []
    /// Changes when slots are dropped; the animated values made before then no longer line up.
    private(set) var layoutVersion = 0

    func update(with items: [ResolvedGlassItem]) {
        let keys = Self.keys(for: items)
        let previouslyPresent = slots.filter(\.isPresent).map(\.item)
        var seen = Set<GlassSlotKey>()
        for (key, item) in zip(keys, items) {
            seen.insert(key)
            if let index = slots.firstIndex(where: { $0.key == key }) {
                slots[index].item = item
                slots[index].removedTarget = nil
            } else {
                let source = Self.source(for: item, key: key, among: previouslyPresent)
                let anchor = item.transition == .identity
                    ? item.frame
                    : source?.frame ?? Self.point(at: item.frame)
                slots.append(GlassSlot(
                    key: key,
                    anchor: anchor,
                    item: item,
                    removedTarget: nil
                ))
            }
        }
        for index in slots.indices where slots[index].isPresent && !seen.contains(slots[index].key) {
            let slot = slots[index]
            let destination = Self.source(for: slot.item, key: slot.key, among: items)
            slots[index].removedTarget = destination?.frame ?? Self.point(at: slot.item.frame)
        }
        if slots.filter({ !$0.isPresent }).count > Self.maxRemovedSlots {
            slots.removeAll { !$0.isPresent }
            layoutVersion += 1
        }
    }

    /// The glass that `item` grows out of (or flows into): the nearest one, for glass with an id and
    /// the matched-geometry transition only.
    static func source(
        for item: ResolvedGlassItem, key: GlassSlotKey, among candidates: [ResolvedGlassItem]
    ) -> ResolvedGlassItem? {
        guard case .id = key, item.transition == .matchedGeometry else { return nil }
        let center = CGPoint(x: item.frame.midX, y: item.frame.midY)
        return candidates.min { lhs, rhs in
            distanceSquared(center, lhs.frame) < distanceSquared(center, rhs.frame)
        }
    }

    /// Ids where given; the rest numbered in order.
    static func keys(for items: [ResolvedGlassItem]) -> [GlassSlotKey] {
        var position = 0
        return items.map { item in
            if let glassID = item.glassID {
                return .id(glassID)
            }
            defer { position += 1 }
            return .position(position)
        }
    }

    private static func point(at frame: CGRect) -> CGRect {
        CGRect(x: frame.midX, y: frame.midY, width: 0, height: 0)
    }

    private static func distanceSquared(_ point: CGPoint, _ frame: CGRect) -> CGFloat {
        let deltaX = frame.midX - point.x
        let deltaY = frame.midY - point.y
        return deltaX * deltaX + deltaY * deltaY
    }
}

// MARK: - Animation

/// Every slot's frame, press scale, pull, press and presence as one animatable vector, relative to the
/// slot's anchor (see `GlassSlot`). The first value is the layout version: while it's fractional, slots
/// were dropped and the layer shows the glass where it ends up instead of mixing up slots.
struct GlassItemVector: VectorArithmetic {
    static let valuesPerSlot = 10
    var values: [Double]

    init(values: [Double]) {
        self.values = values
    }

    init(slots: [GlassSlot], layoutVersion: Int) {
        var values: [Double] = [Double(layoutVersion)]
        values.reserveCapacity(1 + slots.count * Self.valuesPerSlot)
        for slot in slots {
            let item = slot.item
            let anchor = slot.anchor
            var frame = item.frame
            var scale = CGSize(width: item.scaleX, height: item.scaleY)
            var offset = item.offset
            var press = item.pressAmount
            var presence: Double = 1
            if let target = slot.removedTarget {
                frame = target
                scale = CGSize(width: 1, height: 1)
                offset = .zero
                press = 0
                presence = 0
            }
            values += [
                Double(frame.minX - anchor.minX), Double(frame.minY - anchor.minY),
                Double(frame.width - anchor.width), Double(frame.height - anchor.height),
                Double(scale.width - 1), Double(scale.height - 1),
                Double(offset.width), Double(offset.height),
                press, presence
            ]
        }
        self.values = values
    }

    /// The glass to draw now: each slot where this vector puts it, or every present slot where it ends
    /// up if the vector doesn't line up with the slots.
    func items(for slots: [GlassSlot], layoutVersion: Int) -> [ResolvedGlassItem] {
        guard values.count == 1 + slots.count * Self.valuesPerSlot,
              abs(values[0] - Double(layoutVersion)) < 0.001 else {
            return slots.filter(\.isPresent).map(\.item)
        }
        return slots.enumerated().compactMap { index, slot in
            // Identity glass leaves at once.
            if !slot.isPresent, slot.item.transition == .identity { return nil }
            let base = 1 + index * Self.valuesPerSlot
            let value = { CGFloat(values[base + $0]) }
            let anchor = slot.anchor
            var item = slot.item
            item.frame = CGRect(
                x: anchor.minX + value(0),
                y: anchor.minY + value(1),
                width: max(0, anchor.width + value(2)),
                height: max(0, anchor.height + value(3))
            )
            item.scaleX = 1 + value(4)
            item.scaleY = 1 + value(5)
            item.offset = CGSize(width: value(6), height: value(7))
            item.pressAmount = min(1, max(0, values[base + 8]))
            // Identity glass is there at once (its presence never animates from zero).
            item.presence = slot.item.transition == .identity ? 1 : min(1, max(0, values[base + 9]))
            guard item.presence > 0.01, item.frame.width > 0.5, item.frame.height > 0.5 else { return nil }
            return item
        }
    }

    static var zero: GlassItemVector { GlassItemVector(values: []) }

    static func + (lhs: GlassItemVector, rhs: GlassItemVector) -> GlassItemVector {
        combine(lhs, rhs, +)
    }

    static func - (lhs: GlassItemVector, rhs: GlassItemVector) -> GlassItemVector {
        combine(lhs, rhs, -)
    }

    mutating func scale(by rhs: Double) {
        values = values.map { $0 * rhs }
    }

    var magnitudeSquared: Double {
        values.reduce(0) { $0 + $1 * $1 }
    }

    /// Element by element; the shorter vector counts as zeros past its end (a slot not seen yet).
    private static func combine(
        _ lhs: GlassItemVector, _ rhs: GlassItemVector, _ operation: (Double, Double) -> Double
    ) -> GlassItemVector {
        let count = max(lhs.values.count, rhs.values.count)
        return GlassItemVector(values: (0..<count).map { index in
            operation(index < lhs.values.count ? lhs.values[index] : 0,
                      index < rhs.values.count ? rhs.values[index] : 0)
        })
    }
}
