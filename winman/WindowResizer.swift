//
//  WindowResizer.swift
//  winman
//
//  Created by James M. Pridgen on 12/18/17.
//  Copyright © 2017 jmpridgen. All rights reserved.
//

import Cocoa

enum WindowResizer {

    static func fullScreen() {
        let myScreen = NSScreen.main
        var myScreenSize = myScreen?.frame ?? .zero
        myScreenSize = convertRect(myScreenSize)
        positionWindow(myScreenSize)
    }

    static func leftSide() {
        let myScreen = NSScreen.main
        let myScreenSize = myScreen?.frame ?? .zero
        var desiredSize = myScreenSize
        desiredSize.size.width = desiredSize.size.width / 2
        desiredSize = convertRect(desiredSize)
        positionWindow(desiredSize)
    }

    static func rightSide() {
        let myScreen = NSScreen.main
        let myScreenSize = myScreen?.frame ?? .zero
        var desiredSize = myScreenSize
        desiredSize.size.width = desiredSize.size.width / 2
        desiredSize.origin.x = myScreenSize.origin.x + desiredSize.size.width
        desiredSize = convertRect(desiredSize)
        positionWindow(desiredSize)
    }

    private static func positionWindow(_ myRect: CGRect) {
        var myRect = myRect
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
                    guard let newSizeRef = AXValueCreate(.cgSize, &myRect.size),
                          let newPosRef = AXValueCreate(.cgPoint, &myRect.origin) else { continue }
                    AXUIElementSetAttributeValue(windowRef, kAXPositionAttribute as CFString, newPosRef)
                    AXUIElementSetAttributeValue(windowRef, kAXSizeAttribute as CFString, newSizeRef)
                }
            }
        }
    }

    private static func convertRect(_ oldRect: CGRect) -> CGRect {
        var oldRect = oldRect
        for screen in NSScreen.screens {
            let screenX = screen.frame.origin.x
            let screenY = screen.frame.origin.y
            if screenX == 0 && screenY == 0 {
                let primaryScreen = screen
                oldRect.origin.y = -oldRect.origin.y + primaryScreen.frame.size.height - oldRect.size.height
                break
            }
        }
        return oldRect
    }
}
