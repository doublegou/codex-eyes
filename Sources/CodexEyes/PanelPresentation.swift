import AppKit

/// Connect the menu bar button to the dashboard panel.
@MainActor final class PanelPresentation {
    let panel: NSPanel
    let button: NSStatusBarButton
    private let usesNativeExpansion: Bool

    init(panel: NSPanel, button: NSStatusBarButton, usesNativeExpansion: Bool = false) {
        self.panel = panel
        self.button = button
        self.usesNativeExpansion = usesNativeExpansion
    }

    func statusItemLength(for image: NSImage) -> CGFloat {
        guard usesNativeExpansion else { return image.size.width + 8 }
        let singleRing = image.size.width == image.size.height
        return image.size.width + (singleRing ? 4 : 0)
    }

    var statusButtonFrame: NSRect? {
        guard let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    var panelAnchor: NSRect? {
        // AppKit's native selection extends 10 points past each side of the button.
        statusButtonFrame?.insetBy(dx: usesNativeExpansion ? -10 : 0, dy: 0)
    }

    static func origin(in visibleFrame: NSRect, panelSize: NSSize, anchor: NSRect?) -> NSPoint {
        let leftLimit = visibleFrame.minX + 8
        let rightLimit = max(leftLimit, visibleFrame.maxX - panelSize.width - 8)
        let x = min(max(leftLimit, anchor?.minX ?? visibleFrame.maxX - 340), rightLimit)
        let top = anchor.map { $0.minY - 6 } ?? visibleFrame.maxY
        let y = max(visibleFrame.minY + 8, top - panelSize.height)
        return NSPoint(x: x, y: y)
    }

    func show() {
        panel.makeKeyAndOrderFront(nil)
        button.setAccessibilityExpanded(panel.isVisible)
    }

    func hide() {
        panel.orderOut(nil)
        button.setAccessibilityExpanded(false)
    }

    func isStatusButtonClick(at screenPoint: NSPoint) -> Bool {
        statusButtonFrame?.contains(screenPoint) ?? false
    }

    func shouldDismiss(at screenPoint: NSPoint, pinned: Bool, trackingMenu: Bool) -> Bool {
        panel.isVisible && !pinned && !trackingMenu && panel.attachedSheet == nil
            && !isStatusButtonClick(at: screenPoint)
    }
}
