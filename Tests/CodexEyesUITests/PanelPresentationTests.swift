import AppKit
import CodexEyesCore
import XCTest
@testable import CodexEyes

final class PanelPresentationTests: XCTestCase {
    @MainActor func testMenuBarQuotaImageHasSpaceForPlusWeeklyRing() {
        let accounts = DemoData.accounts().accounts
        let pro = MenuBarQuotaImage.make(account: accounts.first { $0.plan == "pro" })
        let plus = MenuBarQuotaImage.make(account: accounts.first { $0.plan == "plus" })
        XCTAssertEqual(pro.size, NSSize(width: 18, height: 18))
        XCTAssertEqual(plus.size, NSSize(width: 39, height: 18))
        XCTAssertTrue(plus.isTemplate)
    }

    @MainActor func testPanelAlignsItsVisibleLeftEdgeAndStaysOnTheScreen() {
        let screen = NSRect(x: -1440, y: 30, width: 1440, height: 900)
        let panelSize = PanelLayout.size
        var button = NSRect(x: -800, y: 925, width: 47, height: 22)
        let leftAligned = PanelPresentation.origin(in: screen, panelSize: panelSize, anchor: button)
        XCTAssertEqual(leftAligned.x, button.minX)
        XCTAssertEqual(leftAligned.y + panelSize.height, button.minY - 6)
        button.origin.x = -120
        let nearRight = PanelPresentation.origin(in: screen, panelSize: panelSize, anchor: button)
        XCTAssertEqual(nearRight.x + panelSize.width, screen.maxX - 8)
        button.origin.x = screen.minX
        let nearLeft = PanelPresentation.origin(in: screen, panelSize: panelSize, anchor: button)
        XCTAssertEqual(nearLeft.x, screen.minX + 8)
    }

    @MainActor func testNativeStatusItemWiderForPlusAndPanelAnchorsToSelectionEdge() throws {
        _ = NSApplication.shared
        let item = NSStatusBar.system.statusItem(withLength: 26)
        defer { NSStatusBar.system.removeStatusItem(item) }
        let button = try XCTUnwrap(item.button)
        let panel = EyesPanel(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        let presentation = PanelPresentation(panel: panel, button: button, usesNativeExpansion: true)
        let accounts = DemoData.accounts().accounts
        let pro = MenuBarQuotaImage.make(account: accounts.first { $0.plan == "pro" })
        let plus = MenuBarQuotaImage.make(account: accounts.first { $0.plan == "plus" })
        XCTAssertEqual(presentation.statusItemLength(for: pro), 22)
        XCTAssertEqual(presentation.statusItemLength(for: plus), 39)
        let buttonFrame = try XCTUnwrap(presentation.statusButtonFrame)
        let anchor = try XCTUnwrap(presentation.panelAnchor)
        XCTAssertEqual(anchor.midX, buttonFrame.midX)
        XCTAssertEqual(anchor.minX, buttonFrame.minX - 10)
        XCTAssertEqual(anchor.minY, buttonFrame.minY)
    }

    @MainActor func testStatusClickTogglesPanelWithoutChangingQuotaImage() async throws {
        _ = NSApplication.shared
        let quotaImage = MenuBarQuotaImage.make(account: DemoData.accounts().accounts.first { $0.plan == "plus" })
        let item = NSStatusBar.system.statusItem(withLength: 26)
        defer { NSStatusBar.system.removeStatusItem(item) }
        let button = try XCTUnwrap(item.button)
        button.image = quotaImage
        let panel = EyesPanel(contentRect: NSRect(x: 100, y: 100, width: 100, height: 100),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        defer { panel.close() }
        let presentation = PanelPresentation(panel: panel, button: button)
        item.length = presentation.statusItemLength(for: quotaImage)
        let target = ToggleTarget(presentation)
        button.target = target
        button.action = #selector(ToggleTarget.toggle)
        button.performClick(nil)
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(panel.isVisible)
        XCTAssertTrue(button.isAccessibilityExpanded())
        XCTAssertTrue(button.image === quotaImage)
        let window = try XCTUnwrap(button.window)
        let bounds = window.convertToScreen(button.convert(button.bounds, to: nil))
        let click = NSPoint(x: bounds.midX, y: bounds.midY)
        // A global mouse monitor must leave status-item clicks for the toggle action.
        XCTAssertFalse(presentation.shouldDismiss(at: click, pinned: false, trackingMenu: false))
        button.performClick(nil)
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertFalse(panel.isVisible)
        XCTAssertFalse(button.isAccessibilityExpanded())
        XCTAssertTrue(button.image === quotaImage)
        button.performClick(nil)
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertTrue(button.isAccessibilityExpanded())
        let outside = NSPoint(x: bounds.minX - 50, y: bounds.minY - 50)
        XCTAssertTrue(presentation.shouldDismiss(at: outside, pinned: false, trackingMenu: false))
        XCTAssertFalse(presentation.shouldDismiss(at: outside, pinned: true, trackingMenu: false))
        XCTAssertFalse(presentation.shouldDismiss(at: outside, pinned: false, trackingMenu: true))
        presentation.hide()
    }
}

@MainActor private final class ToggleTarget: NSObject {
    let presentation: PanelPresentation
    init(_ presentation: PanelPresentation) { self.presentation = presentation }
    @objc func toggle() {
        if presentation.panel.isVisible { presentation.hide() } else { presentation.show() }
    }
}
