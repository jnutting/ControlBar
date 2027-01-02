//
//  ControlBar.swift
//  ControlBar
//
//  Created by Jack Nutting on 2026-09-15.
//

import SwiftUI

/// A movable control group that keeps related actions accessible at an edge of its container.
public struct ControlBar: View {
    let positionBinding: Binding<Position>?
    let items: [ControlBarItem]
    let spacing: CGFloat
    let minimumEdgeInsets: EdgeInsets
    let draggable: Bool
    let showsDropTargetShadow: Bool
    let itemOrder: (Position) -> ItemOrder
    let barFrameBinding: Binding<CGRect?>?

    @State var internalPosition: Position
    @State var offset: CGSize = .zero
    @State var dragOrientation: Position.Orientation?
    @State var dragAnchor: UnitPoint?
    @State var dragStartOrientation: Position.Orientation?
    @State var dragTransitionStartOrientation: Position.Orientation?
    @State var dragStartItemOrder: ItemOrder?
    @State var dragTargetItemOrder: ItemOrder?
    @State var dragStartOrigin: CGPoint?
    @State var controlSize: CGSize = .zero
    @State var dragExclusionFrames: [String: CGRect] = [:]
    @State var dragStartedInExclusion: Bool?
    @State var systemSafeAreaInsets = EdgeInsets()
    @State var itemSizes: [String: CGSize] = [:]
    /// The position where the bar would land if the current drag ended now.
    /// Updated with animation so the drop-target shadow glides between positions.
    @State var dropTargetPosition: Position?

    /// Creates a control bar whose edge position is owned by the caller.
    ///
    /// - Parameters:
    ///   - items: The controls to display in the bar.
    ///   - position: A binding that stores and receives the bar's current edge position.
    ///   - spacing: The distance between adjacent controls.
    ///   - minimumEdgeInsets: The minimum clearance to preserve between the bar and its container edges.
    ///   - draggable: Whether people can drag the bar to a different edge position.
    ///   - showsDropTargetShadow: Whether to show a shadow of the bar at the position it will move to when a drag ends.
    ///   - itemOrder: A function that determines the visual ordering of controls at each position.
    ///   - barFrame: An optional binding that receives the control group's frame in the global coordinate space.
    public init(
        items: [ControlBarItem],
        position: Binding<Position>,
        spacing: CGFloat = 8,
        minimumEdgeInsets: EdgeInsets = EdgeInsets(
            top: 16,
            leading: 16,
            bottom: 16,
            trailing: 16
        ),
        draggable: Bool = true,
        showsDropTargetShadow: Bool = true,
        itemOrder: @escaping (Position) -> ItemOrder = { _ in .normal },
        barFrame: Binding<CGRect?>? = nil
    ) {
        self.positionBinding = position
        self.items = items
        self.spacing = spacing
        self.minimumEdgeInsets = minimumEdgeInsets
        self.draggable = draggable
        self.showsDropTargetShadow = showsDropTargetShadow
        self.itemOrder = itemOrder
        self.barFrameBinding = barFrame
        _internalPosition = State(initialValue: position.wrappedValue)
    }

    /// Creates a control bar that manages its edge position internally.
    ///
    /// - Parameters:
    ///   - items: The controls to display in the bar.
    ///   - position: The bar's initial edge position.
    ///   - spacing: The distance between adjacent controls.
    ///   - minimumEdgeInsets: The minimum clearance to preserve between the bar and its container edges.
    ///   - draggable: Whether people can drag the bar to a different edge position.
    ///   - showsDropTargetShadow: Whether to show a shadow of the bar at the position it will move to when a drag ends.
    ///   - itemOrder: A function that determines the visual ordering of controls at each position.
    ///   - barFrame: An optional binding that receives the control group's frame in the global coordinate space.
    public init(
        items: [ControlBarItem],
        position: Position = .topEdgeLeading,
        spacing: CGFloat = 8,
        minimumEdgeInsets: EdgeInsets = EdgeInsets(
            top: 16,
            leading: 16,
            bottom: 16,
            trailing: 16
        ),
        draggable: Bool = true,
        showsDropTargetShadow: Bool = true,
        itemOrder: @escaping (Position) -> ItemOrder = { _ in .normal },
        barFrame: Binding<CGRect?>? = nil
    ) {
        self.positionBinding = nil
        self.items = items
        self.spacing = spacing
        self.minimumEdgeInsets = minimumEdgeInsets
        self.draggable = draggable
        self.showsDropTargetShadow = showsDropTargetShadow
        self.itemOrder = itemOrder
        self.barFrameBinding = barFrame
        _internalPosition = State(initialValue: position)
    }

    var position: Position {
        positionBinding?.wrappedValue ?? internalPosition
    }

    var layoutItemOrder: ItemOrder {
        dragTargetItemOrder ?? itemOrder(position)
    }

    func setPosition(_ newPosition: Position) {
        if let positionBinding {
            positionBinding.wrappedValue = newPosition
        } else {
            internalPosition = newPosition
        }
    }

    /// The view that lays out the controls, applies safe-area clearance, and handles dragging.
    public var body: some View {
        GeometryReader { geometry in
            let reservedRegionFrames = Self.reservedRegionFrames(from: geometry)
            let edgeInsets = reservedRegionFrames.isEmpty
            ? systemSafeAreaInsets.max(minimumEdgeInsets)
            : minimumEdgeInsets

            ZStack(alignment: .topLeading) {
                if showsDropTargetShadow, let dropTargetPosition {
                    dropTargetShadow(
                        for: dropTargetPosition,
                        containerSize: geometry.size,
                        edgeInsets: edgeInsets,
                        reservedRegionFrames: reservedRegionFrames
                    )
                }

                controlBarPlacement(
                    geometry: geometry,
                    edgeInsets: edgeInsets,
                    reservedRegionFrames: reservedRegionFrames
                )
            }
        }
        .background {
            SystemSafeAreaInsetsReader(insets: $systemSafeAreaInsets)
        }
        .ignoresSafeArea()
    }

    private func controlBarPlacement(
        geometry: GeometryProxy,
        edgeInsets: EdgeInsets,
        reservedRegionFrames: [CGRect]
    ) -> some View {
        ControlBarPlacementLayout(
            position: position,
            offset: offset,
            dragStartOrigin: dragStartOrigin,
            edgeInsets: edgeInsets,
            reservedRegionFrames: reservedRegionFrames
        ) {
            ControlBarContent(
                items: items,
                spacing: spacing,
                orientation: dragOrientation ?? position.orientation,
                itemOrder: layoutItemOrder,
                dragAnchor: dragAnchor,
                dragStartOrientation: dragStartOrientation ?? position.orientation,
                dragTransitionStartOrientation: dragTransitionStartOrientation ?? position.orientation,
                dragStartItemOrder: dragStartItemOrder ?? itemOrder(position),
                dragExclusionFrames: $dragExclusionFrames,
                itemSizes: $itemSizes
            )
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { newSize in
                controlSize = newSize
            }
            .onGeometryChange(for: CGRect.self, of: { proxy in
                proxy.frame(in: .global)
            }) { newFrame in
                barFrameBinding?.wrappedValue = newFrame
            }
            .dynamicTypeSize(.large)
            .modifier(
                ConditionalDragGestureModifier(
                    isEnabled: draggable,
                    gesture: dragGesture(
                        containerSize: geometry.size,
                        edgeInsets: edgeInsets,
                        reservedRegionFrames: reservedRegionFrames
                    )
                )
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .coordinateSpace(.named("controlsContainer"))
    }

    /// A translucent outline of the bar, drawn where the bar will land if the current drag ends.
    private func dropTargetShadow(
        for targetPosition: Position,
        containerSize: CGSize,
        edgeInsets: EdgeInsets,
        reservedRegionFrames: [CGRect]
    ) -> some View {
        let size = dropTargetSize(for: targetPosition.orientation)
        let origin = Self.controlOrigin(
            for: targetPosition,
            controlSize: size,
            containerSize: containerSize,
            edgeInsets: edgeInsets,
            reservedRegionFrames: reservedRegionFrames
        )

        return DropTargetShadowShape()
            .padding(ControlBarContent.contentPadding)
            .frame(width: size.width, height: size.height)
            .position(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.opacity)
    }

}

/// The drop-target capsule. The fill and stroke are fixed opposite extremes, independent of the
/// color scheme, so at least one of them contrasts with whatever content lies underneath.
private struct DropTargetShadowShape: View {
    var body: some View {
        Capsule()
            .fill(Color.black.opacity(0.3))
            .overlay {
                Capsule()
                    .strokeBorder(Color.white.opacity(0.8), lineWidth: 1.5)
            }
    }
}

private struct ConditionalDragGestureModifier<Drag: Gesture>: ViewModifier {
    let isEnabled: Bool
    let gesture: Drag

    func body(content: Content) -> some View {
        if isEnabled {
            content.simultaneousGesture(gesture)
        } else {
            content
        }
    }
}

@MainActor @ViewBuilder
private func previewBackground() -> some View {
    Color.cyan

    GeometryReader { geometry in
        Path { path in
            let width = geometry.size.width
            let height = geometry.size.height

            path.move(to: .zero)
            path.addLine(to: CGPoint(x: width, y: height))
            path.move(to: CGPoint(x: width, y: 0))
            path.addLine(to: CGPoint(x: 0, y: height))
            path.move(to: CGPoint(x: width / 2, y: 0))
            path.addLine(to: CGPoint(x: width / 2, y: height))
            path.move(to: CGPoint(x: 0, y: height / 2))
            path.addLine(to: CGPoint(x: width, y: height / 2))
        }
        .stroke(.white.opacity(0.65), lineWidth: 1)
    }
    .allowsHitTesting(false)
}

@MainActor
private func previewControlBar(extraButton: Bool = false) -> some View {
    let itemSize = Platform.itemSize
    let fontSize = Platform.fontSize

    var items = [
        ControlBarItem(id: "scribble", isInteractive: true) {
            Button {

            } label: {
                Image(systemName: "scribble.variable")
                    .font(.system(size: fontSize, weight: .semibold))
                    .frame(width: itemSize, height: itemSize)
            }
        },
        ControlBarItem(id: "close") {
            Text("X")
                .font(.system(size: fontSize, weight: .semibold))
                .frame(width: itemSize, height: itemSize)
        },
        ControlBarItem(id: "eraser", isInteractive: true) {
            Button {

            } label: {
                Image(systemName: "eraser.fill")
                    .font(.system(size: fontSize, weight: .semibold))
                    .frame(width: itemSize, height: itemSize)
            }
        }
    ]
    if extraButton {
        items.append(
            ControlBarItem(id: "compose", isInteractive: true) {
                Button {

                } label: {
                    Image(systemName: "square.and.pencil.circle")
                        .font(.system(size: fontSize, weight: .semibold))
                        .frame(width: itemSize, height: itemSize)
                }
            }
        )
    }
    return ControlBar(items: items)
        .buttonStyle(.plain)
        .tint(.green)
}

@MainActor
private func previewExtraControlToggle(isOn: Binding<Bool>) -> some View {
    Toggle(
        "Toggle extra control",
        isOn: Binding(
            get: { isOn.wrappedValue },
            set: { newValue in
                withAnimation(.smooth) {
                    isOn.wrappedValue = newValue
                }
            }
        )
    )
    .frame(width: 200)
}

#Preview("Full Screen") {
    @Previewable @State var showsExtraButton = true

    ZStack {
        previewBackground()
        previewExtraControlToggle(isOn: $showsExtraButton)
        previewControlBar(extraButton: showsExtraButton)
    }
    .ignoresSafeArea()
}

#Preview("Square") {
    @Previewable @State var showsExtraButton = true

    VStack {
        ZStack {
            previewBackground()
            previewExtraControlToggle(isOn: $showsExtraButton)
            previewControlBar(extraButton: showsExtraButton)
        }
        .frame(width: 400, height: 400)
    }
}

#Preview("Device") {
    @Previewable @State var showsExtraButton = true

    ZStack {
        previewBackground()
        previewExtraControlToggle(isOn: $showsExtraButton)
        previewControlBar(extraButton: showsExtraButton)
    }
    .ignoresSafeArea()
}

#Preview("Drop Target Contrast") {
    HStack(spacing: 0) {
        ForEach([Color.white, Color.gray, Color.black], id: \.self) { background in
            DropTargetShadowShape()
                .frame(width: 60, height: 180)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(background)
        }
        ZStack {
            previewBackground()
            DropTargetShadowShape()
                .frame(width: 60, height: 180)
        }
    }
    .frame(width: 360, height: 240)
}
