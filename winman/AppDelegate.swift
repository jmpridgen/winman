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
        // A template image: macOS draws it black or white to match the menu bar.
        let myImage = NSImage(named: "MenuBarIcon")
        myImage?.isTemplate = true
        let myButton = statusItem.button
        myButton?.image = myImage
        // Keep the icon at its drawn size (18 points) instead of stretching it to the button.
        myButton?.imageScaling = .scaleProportionallyDown
        //Create menu
        statusItem.menu = createStatusBarMenu()

        myWindowObserver = WindowObserver()

    }


    private func createStatusBarMenu() -> NSMenu {
        let menu = NSMenu()

        // Show the version, e.g. "winman 1.2.0". Debug builds also show the
        // build number, e.g. "winman 1.2.0 (build 17)", to tell test builds apart.
        // With no action set, the menu shows it grayed out.
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        var title = "winman \(version)"
        #if DEBUG
        let build = info?["CFBundleVersion"] as? String ?? "?"
        title += " (build \(build))"
        #endif
        menu.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: ""))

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
