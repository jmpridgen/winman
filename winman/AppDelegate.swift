//
//  AppDelegate.swift
//  winman
//
//  Created by James M. Pridgen on 12/12/17.
//  Copyright © 2017 jmpridgen. All rights reserved.
//

import Cocoa

class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private var myWindowObserver: WindowObserver!

    func applicationDidFinishLaunching(_ aNotification: Notification) {

        requestAccessibilityPermissions()

        // Create status bar
        let statusBar = NSStatusBar.system
        statusItem = statusBar.statusItem(withLength: NSStatusItem.squareLength)
        let imagePath = Bundle.main.path(forResource: "AppIcon", ofType: "icns")

        let myImage = imagePath.flatMap { NSImage(byReferencingFile: $0) }
        // Use template rendering to allow for proper dark mode icon
        // myImage?.isTemplate = true
        // statusItem.image = myImage
        let myButton = statusItem.button
        myButton?.image = myImage
        myButton?.imageScaling = .scaleProportionallyUpOrDown
        //Create menu
        statusItem.menu = createStatusBarMenu()

        myWindowObserver = WindowObserver()

    }


    private func createStatusBarMenu() -> NSMenu {
        let menu = NSMenu()

        // Show the version and build number, e.g. "winman 1.2.0 (build 10)".
        // With no action set, the menu shows it grayed out.
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        menu.addItem(NSMenuItem(title: "winman \(version) (build \(build))", action: nil, keyEquivalent: ""))

//        let settingsMenuItem = NSMenuItem(title: "Settings", action: #selector(handleSettingsClick), keyEquivalent: "")
//        settingsMenuItem.target = self
//        menu.addItem(settingsMenuItem)

        menu.addItem(NSMenuItem.separator())

        let quitMenuItem = NSMenuItem(title: "Quit", action: #selector(handleQuitPress), keyEquivalent: "")
        quitMenuItem.target = self
        menu.addItem(quitMenuItem)

        return menu
    }

    private func requestAccessibilityPermissions() {
        if !AXIsProcessTrusted() {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(options)
        }
    }

    @objc private func handleSettingsClick() {
//        NSLog("You pressed the settings")
    }

    @objc private func handleQuitPress() {
        NSApp.terminate(self)
    }

}
