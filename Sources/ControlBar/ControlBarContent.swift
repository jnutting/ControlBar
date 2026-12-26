//
//  ControlBarContent.swift
//  ControlBar
//
//  Created by Jack Nutting on 2026-09-15.
//

import SwiftUI

struct ControlBarContent: View {
    let items: [ControlBarItem]
    let spacing: CGFloat
    let orientation: ControlBar.Position.Orientation
    let itemOrder: ControlBar.ItemOrder
    let dragAnchor: UnitPoint?
    let dragStartOrientation: ControlBar.Position.Orientation
    let dragTransitionStartOrientation: ControlBar.Position.Orientation
    let dragStartItemOrder: ControlBar.ItemOrder
    @Binding var dragExclusionFrames: [String: CGRect]
    @Binding var itemSizes: [String: CGSize]
    @Namespace private var namespace

    /// The padding between the item layout and the outer edge of the content.
    static let contentPadding: CGFloat = 4

    var body: some View {
        GlassEffectContainer(spacing: spacing) {
            OrientationLayout(
                verticalProgress: orientation == .vertical ? 1 : 0,
                spacing: spacing,
                itemOrder: itemOrder,
                dragAnchor: dragAnchor,
                dragStartItemOrder: dragStartItemOrder,
                dragStartsVertically: dragStartOrientation == .vertical,
                itemTransitionStartsVertically: dragTransitionStartOrientation == .vertical,
                includesBacking: true
            ) {
                controlBacking
                controls
            }
            .padding(Self.contentPadding)
            .glassEffectUnion(id: "controls", namespace: namespace)
        }
        .contentShape(Rectangle())
        .coordinateSpace(.named("controlGroup"))
    }

    private var controlBacking: some View {
        Capsule()
            .fill(Platform.controlBackingColor)
            .overlay {
                Capsule()
                    .stroke(Color.primary.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.12), radius: 10, y: 2)
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var controls: some View {
        ForEach(items) { item in
            item.makeContent()
                .controlBarButtonAppearance()
                // Items are placed at their ideal size, so this records the size
                // each one contributes to the bar in either orientation.
                .onGeometryChange(for: CGSize.self) { proxy in
                    proxy.size
                } action: { newSize in
                    itemSizes[item.id] = newSize
                }
                .glassEffectID(item.id, in: namespace)
                .glassEffectTransition(.matchedGeometry)
                .excludesFromGroupDrag(
                    item.isInteractive,
                    id: item.id,
                    frames: $dragExclusionFrames
                )
        }
    }

}
