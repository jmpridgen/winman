//
//  WindowObserver.swift
//  winman
//
//  Created by James M. Pridgen on 12/18/17.
//  Copyright © 2017 jmpridgen. All rights reserved.
//

import Cocoa

class WindowObserver: NSObject {

    private let overlayPanel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 0, height: 0),
                                       styleMask: .borderless,
                                       backing: .buffered,
                                       defer: true)
    private var windowDidMoveObserver: AXObserver?
    private var windowMoving = false
    private var mouseDown = false

    // How long the cursor must stay in a drop zone before the overlay appears.
    private static let overlayDelay: TimeInterval = 0.15
    private var overlayTimer: Timer?
    private var currentZone: DropZone?
    private var currentZoneScreen: NSScreen?

    // If a drag goes this long without the overlay appearing, show where the
    // drop zones are on every screen until the mouse is released.
    private static let hintDelay: TimeInterval = 1
    // Whether the hints fade out while the blue overlay shows.
    private static let hideHintsWhileOverlayShows = true
    private let hints = DropZoneHints()
    private var hintTimer: Timer?
    private var overlayShownThisDrag = false

    override init() {
        super.init()
        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { incomingEvent in
            self.handleMouseDown(incomingEvent)
        }
        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDragged) { incomingEvent in
            self.handleMouseDragged(incomingEvent)
        }

        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { incomingEvent in
            self.handleMouseUp(incomingEvent)
        }

        addApplicationChangedObserver()
        addFocusedWindowChangedObserver()
        initializeOverlayPanel()
    }

    private func addApplicationChangedObserver() {
        let workspace = NSWorkspace.shared
        workspace.notificationCenter.addObserver(self,
                                                 selector: #selector(handleWorkspaceNotification),
                                                 name: nil,
                                                 object: workspace)
    }

    private func addFocusedWindowChangedObserver() {
        for myApp in NSWorkspace.shared.runningApplications where myApp.isActive {
            let myAppRef = AXUIElementCreateApplication(myApp.processIdentifier)
            var windowList: CFArray?
            AXUIElementCopyAttributeValues(myAppRef, kAXWindowsAttribute as CFString, 0, 99999, &windowList)
            guard let windows = windowList as? [AXUIElement] else { continue }
            for windowRef in windows {
                //Determine whether window is mainwindow
                var isMainRef: CFTypeRef?
                AXUIElementCopyAttributeValue(windowRef, kAXMainAttribute as CFString, &isMainRef)

                guard let isMain = isMainRef as? Bool else { continue }
                if isMain {
                    let myPid = myApp.processIdentifier

                    var observer: AXObserver?
                    AXObserverCreate(myPid, windowDidMoveCallback, &observer)
                    guard let observer else { continue }
                    AXObserverAddNotification(observer, myAppRef, kAXWindowMovedNotification as CFString, Unmanaged.passUnretained(self).toOpaque())
                    CFRunLoopAddSource(RunLoop.current.getCFRunLoop(), AXObserverGetRunLoopSource(observer), .commonModes)

                    // Stop the previous observer before replacing it, so only one is ever active.
                    if let previousObserver = windowDidMoveObserver {
                        CFRunLoopRemoveSource(RunLoop.current.getCFRunLoop(), AXObserverGetRunLoopSource(previousObserver), .commonModes)
                    }
                    windowDidMoveObserver = observer
                }
            }
        }
    }

    private func initializeOverlayPanel() {
        overlayPanel.isReleasedWhenClosed = false
        overlayPanel.hidesOnDeactivate = false
        overlayPanel.isFloatingPanel = true
        // The panel itself is invisible; its content view draws the rounded overlay.
        overlayPanel.backgroundColor = .clear
        overlayPanel.isOpaque = false
        overlayPanel.hasShadow = false
        overlayPanel.ignoresMouseEvents = true
        overlayPanel.contentView = makeOverlayView()

        overlayPanel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) - 1)
        overlayPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        overlayPanel.orderFront(nil)
    }

    private func handleMouseDown(_ event: NSEvent) {
        mouseDown = true
    }

    private func handleMouseUp(_ event: NSEvent) {
        // Only resize when the overlay is showing, so a click that happens to
        // land in a drop zone can never resize a window.
        if windowMoving && overlayPanel.isVisible, let zone = currentZone {
            switch zone {
            case .left:
                WindowResizer.leftSide()
            case .right:
                WindowResizer.rightSide()
            case .fullScreen:
                WindowResizer.fullScreen()
            }
        }
        hideOverlay()
        hints.hide()
        hintTimer?.invalidate()
        hintTimer = nil
        overlayShownThisDrag = false
        currentZone = nil
        currentZoneScreen = nil
        mouseDown = false
        windowMoving = false
    }

    private func handleMouseDragged(_ incomingEvent: NSEvent) {

        let mouseLocation = incomingEvent.locationInWindow
        guard windowMoving else { return }
        startHintTimerIfNeeded()

        let myScreen = getScreenFromEventLocation(mouseLocation)
        let myScreenFrame = myScreen?.frame ?? .zero
        let zone = dropZone(at: mouseLocation, in: myScreenFrame)

        // Still in the same zone: the overlay is showing or about to.
        if zone == currentZone && myScreen === currentZoneScreen { return }

        hideOverlay()
        currentZone = zone
        currentZoneScreen = myScreen
        guard let zone else { return }

        // Wait before showing the overlay, so brief passes through a zone are ignored.
        // The menu bar is the strip between the screen's top and the top of its visible area.
        let menuBarHeight = myScreen.map { $0.frame.maxY - $0.visibleFrame.maxY } ?? 0
        let panelSize = overlayFrame(for: zone, in: myScreenFrame, menuBarHeight: menuBarHeight)
        let timer = Timer(timeInterval: WindowObserver.overlayDelay, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.overlayShownThisDrag = true
            if WindowObserver.hideHintsWhileOverlayShows {
                self.hints.setHidden(true)
            }
            let overlayPanel = self.overlayPanel
            overlayPanel.setFrame(panelSize, display: true)
            // Fade in rather than appearing all at once.
            overlayPanel.alphaValue = 0
            overlayPanel.setIsVisible(true)
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                overlayPanel.animator().alphaValue = 1
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        overlayTimer = timer
    }

    private func hideOverlay() {
        overlayTimer?.invalidate()
        overlayTimer = nil
        overlayPanel.setIsVisible(false)
        hints.setHidden(false)
    }

    // Starts the hint timer once per drag. The timer stays set after it fires,
    // so it doesn't start again until the mouse is released.
    private func startHintTimerIfNeeded() {
        guard hintTimer == nil else { return }
        let timer = Timer(timeInterval: WindowObserver.hintDelay, repeats: false) { [weak self] _ in
            guard let self, self.windowMoving, !self.overlayShownThisDrag else { return }
            // Just below the overlay, so the blue overlay always draws on top.
            self.hints.show(level: NSWindow.Level(rawValue: self.overlayPanel.level.rawValue - 1))
        }
        RunLoop.main.add(timer, forMode: .common)
        hintTimer = timer
    }

    private func overlayFrame(for zone: DropZone, in myScreenFrame: CGRect, menuBarHeight: CGFloat) -> NSRect {
        var frame: NSRect
        switch zone {
        case .left:
            frame = NSRect(x: myScreenFrame.origin.x, y: myScreenFrame.origin.y, width: myScreenFrame.size.width / 2, height: myScreenFrame.size.height)
        case .right:
            frame = NSRect(x: myScreenFrame.origin.x + myScreenFrame.size.width / 2, y: myScreenFrame.origin.y, width: myScreenFrame.size.width / 2, height: myScreenFrame.size.height)
        case .fullScreen:
            frame = NSRect(x: myScreenFrame.origin.x, y: myScreenFrame.origin.y, width: myScreenFrame.size.width, height: myScreenFrame.size.height)
        }
        // Keep the overlay below the menu bar. Screen coordinates start at the
        // bottom, so trimming the height moves the top edge down.
        frame.size.height -= menuBarHeight
        return frame
    }

    @objc private func handleWorkspaceNotification() {
        addFocusedWindowChangedObserver()
    }

    fileprivate func handleWindowMoved(_ element: AXUIElement) {
        // Only count moves of the app's main window, which is the window that gets
        // resized. Apps like Fusion 360 also report moves of their dialogs and palettes.
        var isMainRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXMainAttribute as CFString, &isMainRef)
        guard (isMainRef as? Bool) == true else { return }

        if mouseDown {
            windowMoving = true
        }
        else {
            windowMoving = false
        }
    }
}

// The overlay's look: a rounded shape inset from the screen edges, tinted
// winman's blue, with a thin border. Liquid Glass on macOS 26 and later,
// a blue gradient on older versions.
private let overlayBlue = NSColor(red: 52.0/255, green: 152.0/255, blue: 219.0/255, alpha: 1.0)
private let overlayInset: CGFloat = 0
private let overlayCornerRadius: CGFloat = 22

private func makeOverlayView() -> NSView {
    let container = NSView()

    let border = NSView()
    border.wantsLayer = true
    border.layer?.cornerRadius = overlayCornerRadius
    border.layer?.borderWidth = 2
    border.layer?.borderColor = overlayBlue.withAlphaComponent(0.9).cgColor

    let shape: NSView
    if #available(macOS 26.0, *) {
        let glass = NSGlassEffectView()
        glass.style = .clear
        glass.cornerRadius = overlayCornerRadius
        glass.tintColor = overlayBlue.withAlphaComponent(0.35)
        shape = glass
    } else {
        // A layer-hosting view: the gradient layer resizes with the view.
        let gradient = CAGradientLayer()
        gradient.colors = [overlayBlue.withAlphaComponent(0.55).cgColor,
                           overlayBlue.withAlphaComponent(0.30).cgColor]
        gradient.cornerRadius = overlayCornerRadius
        let gradientView = NSView()
        gradientView.layer = gradient
        gradientView.wantsLayer = true
        shape = gradientView
    }

    // The border is added after the shape, so it draws on top of it.
    pin(shape, inside: container, inset: overlayInset)
    pin(border, inside: container, inset: overlayInset)
    return container
}

private func pin(_ view: NSView, inside container: NSView, inset: CGFloat) {
    view.translatesAutoresizingMaskIntoConstraints = false
    container.addSubview(view)
    NSLayoutConstraint.activate([
        view.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: inset),
        view.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -inset),
        view.topAnchor.constraint(equalTo: container.topAnchor, constant: inset),
        view.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -inset),
    ])
}

private enum DropZone {
    case left, right, fullScreen
}

// Drop zone sizes: the left and right zones are strips this wide along each
// screen edge, and the full screen zone is a box this deep, centered at the top.
let dropZoneDepth: CGFloat = 100
let fullScreenZoneWidth: CGFloat = 200

private func dropZone(at mouseLocation: NSPoint, in myScreenFrame: CGRect) -> DropZone? {
    if mouseIsOnLeft(mouseLocation, myScreenFrame) {
        return .left
    } else if mouseIsOnRight(mouseLocation, myScreenFrame) {
        return .right
    } else if mouseIsOnFullScreen(mouseLocation, myScreenFrame) {
        return .fullScreen
    }
    return nil
}

private func mouseIsOnLeft(_ mouseLocation: NSPoint, _ myScreenFrame: CGRect) -> Bool {
    let rectangleToCheck = CGRect(x: myScreenFrame.origin.x, y: myScreenFrame.origin.y, width: dropZoneDepth, height: myScreenFrame.size.height)
    return rectangleToCheck.contains(mouseLocation)
}

private func mouseIsOnRight(_ mouseLocation: NSPoint, _ myScreenFrame: CGRect) -> Bool {
    let rectangleToCheck = CGRect(x: myScreenFrame.origin.x + myScreenFrame.size.width - dropZoneDepth, y: myScreenFrame.origin.y, width: dropZoneDepth, height: myScreenFrame.size.height)
    return rectangleToCheck.contains(mouseLocation)
}

private func mouseIsOnFullScreen(_ mouseLocation: NSPoint, _ myScreenFrame: CGRect) -> Bool {
    let rectangleToCheck = CGRect(x: myScreenFrame.origin.x + myScreenFrame.size.width / 2 - fullScreenZoneWidth / 2, y: myScreenFrame.origin.y + myScreenFrame.size.height - dropZoneDepth, width: fullScreenZoneWidth, height: dropZoneDepth)
    return rectangleToCheck.contains(mouseLocation)
}

private func windowDidMoveCallback(_ observer: AXObserver, _ elementRef: AXUIElement, _ notification: CFString, _ refcon: UnsafeMutableRawPointer?) {
    guard let refcon else { return }
    let windowObserver = Unmanaged<WindowObserver>.fromOpaque(refcon).takeUnretainedValue()
    windowObserver.handleWindowMoved(elementRef)
}

// find out which screen the event occurred in
private func getScreenFromEventLocation(_ mouseLocation: NSPoint) -> NSScreen? {
    for screen in NSScreen.screens {
        let isPointInsideScreen = screen.frame.contains(mouseLocation)
        if isPointInsideScreen {
            return screen
        }
    }
    // if we can't find the screen, just return the main screen
    return NSScreen.main
}
