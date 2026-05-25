//
//  My2048GameApp.swift
//  My2048Game
//
//  Created by Apple on 2026/05/08.
//

import SwiftUI

@main
struct My2048GameApp: App {
    init() {
        BundledFontRegistrar.registerFonts()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
