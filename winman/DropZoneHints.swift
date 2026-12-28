//
//  DropZoneHints.swift
//  winman
//

import Cocoa

// Shows where the drop zones are on every screen: a dark translucent shape the
// size of each zone, with a short label. WindowObserver shows the hints when a
// drag goes on for a while without reaching a zone.
final class DropZoneHints {

    private static let inset: CGFloat = 8
    private static let cornerRadius: CGFloat = 16

    private var panels: [NSPanel] = []
    private(set) var isShowing = false

    func show(level: NSWindow.Level) {
        guard !isShowing else { return }
        isShowing = true
        panels = NSScreen.screens.map { makePanel(for: $0, level: level) }
        for panel in panels {
            panel.alphaValue = 0
            panel.orderFront(nil)
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            for panel in panels {
                panel.animator().alphaValue = 1
            }
        }
    }

    func hide() {
        isShowing = false
        panels.forEach { $0.orderOut(nil) }
        panels = []
    }

    // Hides or restores the hints without removing them, for example while the
    // blue overlay shows.
    func setHidden(_ hidden: Bool) {
        for panel in panels {
            panel.alphaValue = hidden ? 0 : 1
        }
    }

    // One transparent panel per screen, below the menu bar, holding the three hints.
    private func makePanel(for screen: NSScreen, level: NSWindow.Level) -> NSPanel {
        let menuBarHeight = screen.frame.maxY - screen.visibleFrame.maxY
        var frame = screen.frame
        frame.size.height -= menuBarHeight

        let panel = NSPanel(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        panel.setFrame(frame, display: false)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = level
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        // The full screen zone's top part is under the menu bar, so only the rest shows.
        let width = frame.width
        let height = frame.height
        let topDepth = max(dropZoneDepth - menuBarHeight, 40)
        let content = NSView(frame: NSRect(origin: .zero, size: frame.size))
        content.addSubview(makeHint("Drag here for left side",
                                    frame: NSRect(x: 0, y: 0, width: dropZoneDepth, height: height)))
        content.addSubview(makeHint("Drag here for right side",
                                    frame: NSRect(x: width - dropZoneDepth, y: 0, width: dropZoneDepth, height: height)))
        content.addSubview(makeHint("Drag here for full screen",
                                    frame: NSRect(x: (width - fullScreenZoneWidth) / 2, y: height - topDepth,
                                                  width: fullScreenZoneWidth, height: topDepth)))
        panel.contentView = content
        return panel
    }

    // A zone hint: dark glass on macOS 26 and later, a dark fill on older
    // versions, with a thin light border and a centered label.
    private func makeHint(_ text: String, frame zoneFrame: NSRect) -> NSView {
        let hint = NSView(frame: zoneFrame.insetBy(dx: Self.inset, dy: Self.inset))
        let bounds = hint.bounds

        let shape: NSView
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView(frame: bounds)
            glass.style = .clear
            glass.cornerRadius = Self.cornerRadius
            glass.tintColor = NSColor.black.withAlphaComponent(0.4)
            shape = glass
        } else {
            shape = NSView(frame: bounds)
            shape.wantsLayer = true
            shape.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.4).cgColor
            shape.layer?.cornerRadius = Self.cornerRadius
        }
        hint.addSubview(shape)

        let border = NSView(frame: bounds)
        border.wantsLayer = true
        border.layer?.cornerRadius = Self.cornerRadius
        border.layer?.borderWidth = 1
        border.layer?.borderColor = NSColor.white.withAlphaComponent(0.35).cgColor
        hint.addSubview(border)

        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        label.alignment = .center
        label.preferredMaxLayoutWidth = bounds.width - 16
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.5)
        shadow.shadowBlurRadius = 3
        label.shadow = shadow
        let size = label.fittingSize
        label.frame = NSRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2,
                             width: size.width, height: size.height)
        hint.addSubview(label)
        return hint
    }
}
