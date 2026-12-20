//
//  main.swift
//  winman
//
//  Created by James M. Pridgen on 12/12/17.
//  Copyright © 2017 jmpridgen. All rights reserved.
//

import Cocoa

NSLog("Loading main.swift")

let application = NSApplication.shared

let appDelegate = AppDelegate()

application.delegate = appDelegate
application.run()
exit(EXIT_SUCCESS)
