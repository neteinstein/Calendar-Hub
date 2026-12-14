import AppKit

extension NSWindow {
    /// Shows the window in front of other apps' windows, on the Space the user is on.
    ///
    /// A menu bar app isn't always allowed to come to the front: `makeKeyAndOrderFront` alone
    /// can leave the window behind the app that was active, or on the Space it was last shown
    /// on, or in the Dock if it was minimized. Then a button that opens it seems to do nothing.
    @MainActor
    func bringToFront() {
        if NSApp.isHidden { NSApp.unhideWithoutActivation() }
        if isMiniaturized { deminiaturize(nil) }
        collectionBehavior.insert(.moveToActiveSpace)
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        orderFrontRegardless()
    }
}
