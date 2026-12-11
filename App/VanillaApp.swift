//
//  VanillaApp.swift
//  Vanilla
//
//  Created by Lucas Radouch on 9/5/24.
//

import SwiftUI

@main
struct VanillaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
