//
//  WelcomeWindow.swift
//  winman
//

import Cocoa

// A one-time welcome window with a short demo, shown on first launch.
final class WelcomeWindowController: NSWindowController, NSWindowDelegate {

    convenience init(logo: NSImage?) {
        let window = NSWindow(contentRect: .zero,
                              styleMask: [.titled, .closable, .fullSizeContentView],
                              backing: .buffered,
                              defer: false)
        window.title = "Welcome to winman"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        self.init(window: window)
        window.delegate = self

        let content = Self.makeContent(logo: logo, target: self)
        window.contentView = content
        window.setContentSize(content.fittingSize)
    }

    // Shows the window and waits until the user clicks Get Started or closes it.
    func runModal() {
        guard let window else { return }
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.runModal(for: window)
        window.orderOut(nil)
    }

    @objc private func getStarted() {
        NSApp.stopModal()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.stopModal()
    }

    private static func makeContent(logo: NSImage?, target: WelcomeWindowController) -> NSView {
        let demoWidth: CGFloat = 480

        let logoView = NSImageView(image: logo ?? NSImage())
        logoView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            logoView.widthAnchor.constraint(equalToConstant: 96),
            logoView.heightAnchor.constraint(equalToConstant: 96),
        ])

        let title = NSTextField(labelWithString: "Welcome to winman")
        title.font = .systemFont(ofSize: 26, weight: .bold)

        let subtitle = NSTextField(labelWithString: "A simple, lightweight window resizer.")
        subtitle.font = .systemFont(ofSize: 15)
        subtitle.textColor = .secondaryLabelColor

        // The demo GIF from the README, framed like a small screen.
        let demo = NSImageView()
        demo.image = Bundle.main.url(forResource: "welcome", withExtension: "gif").flatMap(NSImage.init(contentsOf:))
        demo.animates = true
        demo.imageScaling = .scaleProportionallyUpOrDown
        demo.wantsLayer = true
        demo.layer?.cornerRadius = 10
        demo.layer?.masksToBounds = true
        demo.layer?.borderWidth = 1
        demo.layer?.borderColor = NSColor.black.withAlphaComponent(0.12).cgColor
        let demoSize = demo.image?.size ?? NSSize(width: 800, height: 520)
        demo.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            demo.widthAnchor.constraint(equalToConstant: demoWidth),
            demo.heightAnchor.constraint(equalToConstant: demoWidth * demoSize.height / demoSize.width),
        ])

        let lead = NSTextField(labelWithString: "Drag a window and release when the overlay appears.")
        lead.font = .systemFont(ofSize: 13, weight: .medium)

        let button = NSButton(title: "Get Started", target: target, action: #selector(getStarted))
        button.keyEquivalent = "\r"
        button.controlSize = .large

        let stack = NSStackView(views: [logoView, title, subtitle, demo, lead, button])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 6
        stack.setCustomSpacing(10, after: logoView)
        stack.setCustomSpacing(28, after: subtitle)
        stack.setCustomSpacing(18, after: demo)
        stack.setCustomSpacing(24, after: lead)
        stack.translatesAutoresizingMaskIntoConstraints = false

        // Pin the stack inside a plain view so the side margins hold.
        // The extra top inset clears the transparent title bar.
        let container = NSView()
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 44),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -28),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 40),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -40),
        ])
        return container
    }
}
