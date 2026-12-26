//
//  ControlBar+Internals.swift
//  ControlBar
//
//  Created by Jack Nutting on 2026-09-15.
//
import SwiftUI

extension ControlBar {
    func dragGesture(
        containerSize: CGSize,
        edgeInsets: EdgeInsets,
        reservedRegionFrames: [CGRect]
    ) -> some Gesture {
        DragGesture(coordinateSpace: .named("controlsContainer"))
            .onChanged { gesture in
                if dragStartOrigin == nil, controlSize.width > 0, controlSize.height > 0 {
                    let startOrigin = Self.controlOrigin(
                        for: position,
                        controlSize: controlSize,
                        containerSize: containerSize,
                        edgeInsets: edgeInsets,
                        reservedRegionFrames: reservedRegionFrames
                    )
                    let localStartLocation = CGPoint(
                        x: gesture.startLocation.x - startOrigin.x,
                        y: gesture.startLocation.y - startOrigin.y
                    )
                    dragStartedInExclusion = dragExclusionFrames.values.contains {
                        $0.contains(localStartLocation)
                    }

                    guard dragStartedInExclusion == false else { return }

                    dragStartOrigin = startOrigin
                    dragAnchor = UnitPoint(
                        x: min(max((gesture.startLocation.x - startOrigin.x) / controlSize.width, 0), 1),
                        y: min(max((gesture.startLocation.y - startOrigin.y) / controlSize.height, 0), 1)
                    )
                    dragStartOrientation = position.orientation
                    dragTransitionStartOrientation = position.orientation
                    dragStartItemOrder = itemOrder(position)
                    dragTargetItemOrder = itemOrder(position)
                    withAnimation(.easeOut(duration: 0.15)) {
                        dropTargetPosition = position
                    }
                }

                guard dragStartedInExclusion == false else { return }
                offset = gesture.translation

                let proposedPosition = Self.newPosition(
                    fingerLocation: gesture.location,
                    oldPosition: position,
                    containerSize: containerSize
                )
                let proposedOrientation = proposedPosition.orientation
                let proposedItemOrder = itemOrder(proposedPosition)
                let currentOrientation = dragOrientation ?? position.orientation
                let currentItemOrder = dragTargetItemOrder ?? itemOrder(position)

                if proposedOrientation != currentOrientation || proposedItemOrder != currentItemOrder {
                    var transaction = Transaction(animation: .smooth(duration: 0.3, extraBounce: 0.2))
                    transaction.disablesAnimations = false
                    withTransaction(transaction) {
                        dragTransitionStartOrientation = currentOrientation
                        dragStartItemOrder = currentItemOrder
                        dragOrientation = proposedOrientation
                        dragTargetItemOrder = proposedItemOrder
                    }
                }

                if proposedPosition != position {
                    setPosition(proposedPosition)
                }

                if proposedPosition != dropTargetPosition {
                    withAnimation(.smooth(duration: 0.3)) {
                        dropTargetPosition = proposedPosition
                    }
                }
            }
            .onEnded { gesture in
                guard dragStartedInExclusion == false else {
                    dragStartedInExclusion = nil
                    return
                }

                let newPosition = Self.newPosition(
                    fingerLocation: gesture.location,
                    oldPosition: position,
                    containerSize: containerSize
                )
                let currentOrigin = dragStartOrigin ?? Self.controlOrigin(
                    for: position,
                    controlSize: controlSize,
                    containerSize: containerSize,
                    edgeInsets: edgeInsets,
                    reservedRegionFrames: reservedRegionFrames
                )
                let destinationOrigin = Self.controlOrigin(
                    for: newPosition,
                    controlSize: controlSize,
                    containerSize: containerSize,
                    edgeInsets: edgeInsets,
                    reservedRegionFrames: reservedRegionFrames
                )
                let distance = hypot(
                    destinationOrigin.x - currentOrigin.x - gesture.translation.width,
                    destinationOrigin.y - currentOrigin.y - gesture.translation.height
                )
                let duration = min(
                    max(TimeInterval(distance / 800), 0.16),
                    0.45
                )

                withAnimation(.smooth(duration: duration)) {
                    setPosition(newPosition)
                    dragOrientation = nil
                    dragAnchor = nil
                    dragStartOrientation = nil
                    dragTransitionStartOrientation = nil
                    dragStartItemOrder = nil
                    dragTargetItemOrder = nil
                    dragStartOrigin = nil
                    dragStartedInExclusion = nil
                    dropTargetPosition = nil
                    offset = .zero
                }
            }
    }

    /// The size the bar will have when it comes to rest in the given orientation.
    ///
    /// During a drag, `controlSize` reflects the bar's in-flight orientation
    /// animation, so this instead derives the resting size from the measured
    /// item sizes, falling back to `controlSize` until every item is measured.
    func dropTargetSize(for orientation: Position.Orientation) -> CGSize {
        let sizes = items.compactMap { itemSizes[$0.id] }
        guard !sizes.isEmpty, sizes.count == items.count else { return controlSize }

        let arrangedSize = OrientationLayout.arrangedSize(
            of: sizes,
            spacing: spacing,
            orientation: orientation
        )
        let padding = ControlBarContent.contentPadding * 2
        return CGSize(
            width: arrangedSize.width + padding,
            height: arrangedSize.height + padding
        )
    }

    nonisolated static func controlOrigin(
        for position: Position,
        controlSize: CGSize,
        containerSize: CGSize,
        edgeInsets: EdgeInsets,
        reservedRegionFrames: [CGRect]
    ) -> CGPoint {
        let minimumX = edgeInsets.leading
        let maximumX = max(minimumX, containerSize.width - edgeInsets.trailing - controlSize.width)
        let minimumY = edgeInsets.top
        let maximumY = max(minimumY, containerSize.height - edgeInsets.bottom - controlSize.height)
        let origin = CGPoint(
            x: position.horizontalLocation == .leading ? minimumX : maximumX,
            y: position.verticalLocation == .top ? minimumY : maximumY
        )
        let controlFrame = CGRect(origin: origin, size: controlSize)
        let intersectingRegions = reservedRegionFrames.filter(controlFrame.intersects)

        guard !intersectingRegions.isEmpty else { return origin }

        // Moves the bar past the intersecting regions along the x axis, toward
        // the opposite side of the container from its horizontal location.
        let shiftedX: CGFloat = switch position.horizontalLocation {
        case .leading:
            max(origin.x, intersectingRegions.map(\.maxX).max() ?? origin.x)
        case .trailing:
            min(origin.x, (intersectingRegions.map(\.minX).min() ?? origin.x + controlSize.width) - controlSize.width)
        }

        // Moves the bar past the intersecting regions along the y axis, toward
        // the opposite side of the container from its vertical location.
        let shiftedY: CGFloat = switch position.verticalLocation {
        case .top:
            max(origin.y, intersectingRegions.map(\.maxY).max() ?? origin.y)
        case .bottom:
            min(origin.y, (intersectingRegions.map(\.minY).min() ?? origin.y + controlSize.height) - controlSize.height)
        }

        let alongAxis: CGPoint
        let acrossAxis: CGPoint
        switch position.orientation {
        case .horizontal:
            alongAxis = CGPoint(x: shiftedX, y: origin.y)
            acrossAxis = CGPoint(x: origin.x, y: shiftedY)
        case .vertical:
            alongAxis = CGPoint(x: origin.x, y: shiftedY)
            acrossAxis = CGPoint(x: shiftedX, y: origin.y)
        }

        // Sliding along the bar's own axis keeps it flush with its edge, which suits
        // small corner cutouts. A region that spans the edge (such as a full-width
        // status bar strip) can't be cleared that way: clamping the slide would
        // push the bar into the opposite corner. In that case, move the bar away
        // from the edge instead.
        func isInBounds(_ point: CGPoint) -> Bool {
            point.x >= minimumX && point.x <= maximumX
            && point.y >= minimumY && point.y <= maximumY
        }

        if isInBounds(alongAxis) {
            return alongAxis
        }
        if isInBounds(acrossAxis) {
            return acrossAxis
        }

        // Neither candidate fits; keep the bar at its edge, clamped away from the region.
        return CGPoint(
            x: min(max(acrossAxis.x, minimumX), maximumX),
            y: min(max(acrossAxis.y, minimumY), maximumY)
        )
    }

    static func reservedRegionFrames(from geometry: GeometryProxy) -> [CGRect] {
#if os(iOS)
        if #available(iOS 27.1, *) {
            geometry.reservedRegions(kind: .occlusion).map(\.frame)
        } else {
            []
        }
#else
        []
#endif
    }

    static func newPosition(
        fingerLocation: CGPoint,
        oldPosition: Position,
        containerSize: CGSize
    ) -> Position {
        let horizontalDistance = fingerLocation.x - containerSize.width / 2
        let verticalDistance = fingerLocation.y - containerSize.height / 2

        // Normalize the axes so the comparison follows the center-to-corner
        // boundaries even when the container isn't square.
        let horizontalMagnitude = abs(horizontalDistance) * containerSize.height
        let verticalMagnitude = abs(verticalDistance) * containerSize.width
        let isLeading = horizontalDistance < 0
        let isTop = verticalDistance < 0

        if horizontalMagnitude > verticalMagnitude {
            if isLeading {
                return isTop ? .leadingEdgeTop : .leadingEdgeBottom
            } else {
                return isTop ? .trailingEdgeTop : .trailingEdgeBottom
            }
        } else if verticalMagnitude > horizontalMagnitude {
            if isTop {
                return isLeading ? .topEdgeLeading : .topEdgeTrailing
            } else {
                return isLeading ? .bottomEdgeLeading : .bottomEdgeTrailing
            }
        } else {
            return oldPosition
        }
    }
}
