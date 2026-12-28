//
//  AppDelegate.swift
//  winman
//
//  Created by James M. Pridgen on 12/12/17.
//  Copyright © 2017 jmpridgen. All rights reserved.
//

import Cocoa
import ServiceManagement

class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {

    private static let repoURL = URL(string: "https://github.com/jmpridgen/winman")!
    private static let accessibilitySettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
    private static let welcomeShownKey = "welcomeShown"
    private static let loginPromptSuppressedKey = "loginItemPromptSuppressed"

    // The badge dot sits on the top right of the 18-point menu bar glyph.
    private static let badgeCenter = NSPoint(x: 15.25, y: 2.75) // from the glyph's top left
    private static let badgeRadius: CGFloat = 2.5
    private static let badgeGap: CGFloat = 1.25

    private enum Badge { case none, error, update }

    private var statusItem: NSStatusItem!
    private var myWindowObserver: WindowObserver!
    private let updateChecker = UpdateChecker()
    private var permissionTimer: Timer?
    private var glyph: NSImage?
    private var badgedGlyph: NSImage?
    private let badgeView = NSView()

    func applicationDidFinishLaunching(_ aNotification: Notification) {

        // Create status bar
        let statusBar = NSStatusBar.system
        statusItem = statusBar.statusItem(withLength: NSStatusItem.squareLength)
        // Template images: macOS draws them black or white to match the menu bar.
        glyph = NSImage(named: "MenuBarIcon")
        glyph?.isTemplate = true
        badgedGlyph = glyph.map(Self.knockOutBadge)
        if let button = statusItem.button {
            button.image = glyph
            // Keep the icon at its drawn size (18 points) instead of stretching it to the button.
            button.imageScaling = .scaleProportionallyDown
            addBadgeView(to: button)
        }
        // The menu is rebuilt each time it opens, in menuNeedsUpdate.
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        myWindowObserver = WindowObserver()

        // Show one dialog at a time: welcome, login item, then Accessibility.
        showWelcomeIfNeeded()
        promptToOpenAtLoginIfNeeded()
        requestAccessibilityPermissions()
        refreshStatus()

        updateChecker.onChange = { [weak self] in self?.refreshStatus() }
        updateChecker.start()
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        let trusted = refreshStatus()
        menu.removeAllItems()

        if !trusted {
            menu.addItem(statusMenuItem(color: .systemRed,
                                        title: "winman needs Accessibility access",
                                        detail: "Click to turn it on in System Settings.",
                                        action: #selector(openAccessibilitySettings)))
            menu.addItem(NSMenuItem.separator())
        }
        if let release = updateChecker.availableRelease {
            menu.addItem(statusMenuItem(color: .systemOrange,
                                        title: "winman \(release.version) is available",
                                        detail: "Click to download it from GitHub.",
                                        action: #selector(openLatestRelease)))
            menu.addItem(NSMenuItem.separator())
        }

        menu.addItem(menuItem("About winman", #selector(showAbout)))
        menu.addItem(menuItem("Enjoying winman? Star it on GitHub", #selector(openGitHub)))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(menuItem("Quit", #selector(handleQuitPress)))
    }

    private func menuItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    // A clickable two-line item: a colored dot matching the menu bar badge, a bold
    // title, and a short detail line indented under the title. The dot is text,
    // since macOS doesn't show item images in this menu.
    private func statusMenuItem(color: NSColor, title: String, detail: String, action: Selector) -> NSMenuItem {
        let item = menuItem(title, action)
        let bold = NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)
        let dot = NSAttributedString(string: "● ", attributes: [.font: bold, .foregroundColor: color])
        let detailIndent = NSMutableParagraphStyle()
        detailIndent.firstLineHeadIndent = dot.size().width

        let text = NSMutableAttributedString(attributedString: dot)
        text.append(NSAttributedString(string: title + "\n", attributes: [.font: bold]))
        text.append(NSAttributedString(string: detail, attributes: [
            .font: NSFont.menuFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: detailIndent,
        ]))
        item.attributedTitle = text
        return item
    }

    // The standard About panel shows the app icon and the version and build number
    // from Info.plist. Below them: the welcome window's one-line description and a
    // link to the GitHub page.
    @objc private func showAbout() {
        bringToFront()
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        let font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        let credits = NSMutableAttributedString(string: "A simple, lightweight window resizer.\n", attributes: [
            .font: font,
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: centered,
        ])
        credits.append(NSAttributedString(string: "github.com/jmpridgen/winman", attributes: [
            .font: font,
            .link: Self.repoURL,
            .paragraphStyle: centered,
        ]))
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    @objc private func openAccessibilitySettings() {
        NSWorkspace.shared.open(Self.accessibilitySettingsURL)
    }

    @objc private func openLatestRelease() {
        if let release = updateChecker.availableRelease {
            NSWorkspace.shared.open(release.url)
        }
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(Self.repoURL)
    }

    @objc private func handleQuitPress() {
        NSApp.terminate(self)
    }

    // MARK: - Status and badge

    private func requestAccessibilityPermissions() {
        if !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(options)
        }
    }

    // Shows a red badge while winman lacks Accessibility access, checking again
    // every 2 seconds until it has it, or an orange badge when an update is
    // available. Returns whether winman has Accessibility access.
    @discardableResult
    private func refreshStatus() -> Bool {
        let trusted = AXIsProcessTrusted()
        if trusted {
            permissionTimer?.invalidate()
            permissionTimer = nil
        } else if permissionTimer == nil {
            permissionTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
                self?.refreshStatus()
            }
        }
        setBadge(!trusted ? .error : updateChecker.availableRelease != nil ? .update : .none)
        return trusted
    }

    private func setBadge(_ badge: Badge) {
        statusItem.button?.image = badge == .none ? glyph : badgedGlyph
        badgeView.isHidden = badge == .none
        badgeView.layer?.backgroundColor = (badge == .error ? NSColor.systemRed : NSColor.systemOrange).cgColor
    }

    // The dot is a small view over the status button, so the glyph can stay a
    // template image that matches the menu bar.
    private func addBadgeView(to button: NSStatusBarButton) {
        let size = Self.badgeRadius * 2
        let glyphOrigin = NSPoint(x: button.bounds.midX - 9, y: button.bounds.midY - 9)
        let centerY = button.isFlipped ? glyphOrigin.y + Self.badgeCenter.y : glyphOrigin.y + 18 - Self.badgeCenter.y
        badgeView.frame = NSRect(x: glyphOrigin.x + Self.badgeCenter.x - Self.badgeRadius,
                                 y: centerY - Self.badgeRadius, width: size, height: size)
        badgeView.wantsLayer = true
        badgeView.layer?.cornerRadius = Self.badgeRadius
        badgeView.isHidden = true
        button.addSubview(badgeView)
    }

    // The glyph with a gap cut out around the badge dot.
    private static func knockOutBadge(from glyph: NSImage) -> NSImage {
        let image = NSImage(size: glyph.size, flipped: true) { rect in
            glyph.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            NSGraphicsContext.current?.compositingOperation = .clear
            let r = badgeRadius + badgeGap
            NSBezierPath(ovalIn: NSRect(x: badgeCenter.x - r, y: badgeCenter.y - r, width: r * 2, height: r * 2)).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: - Dialogs

    private func showWelcomeIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.welcomeShownKey) else { return }
        bringToFront()
        WelcomeWindowController(logo: NSApp.applicationIconImage).runModal()
        defaults.set(true, forKey: Self.welcomeShownKey)
    }

    // Offer to open winman at login, unless it already does or the user
    // checked "Don't show again". Login items need macOS 13 or later.
    private func promptToOpenAtLoginIfNeeded() {
        guard #available(macOS 13, *) else { return }
        let service = SMAppService.mainApp
        let defaults = UserDefaults.standard
        guard service.status != .enabled,
              !defaults.bool(forKey: Self.loginPromptSuppressedKey) else { return }

        let alert = NSAlert()
        alert.messageText = "Open winman at login?"
        alert.informativeText = "It will be ready after every restart, without having to open it yourself."
        alert.addButton(withTitle: "Open at Login")
        alert.addButton(withTitle: "Not Now")
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't show again"
        bringToFront()
        let response = alert.runModal()

        if alert.suppressionButton?.state == .on {
            defaults.set(true, forKey: Self.loginPromptSuppressedKey)
        }
        guard response == .alertFirstButtonReturn else { return }

        do {
            try service.register()
        } catch {
            NSLog("winman: login item registration failed: \(error)")
        }
        // If the user turned winman off in Login Items before, macOS needs them
        // to turn it back on there.
        if service.status != .enabled {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    // winman has no Dock icon, so bring it forward for its dialogs.
    private func bringToFront() {
        if #available(macOS 14, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

}
