//
//  AppDelegate.swift
//  Vanilla
//
//  Created by Lucas Radouch on 9/17/24.
//

import SwiftUI
import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var mainWindow: NSWindow?
    private var baseIcon: NSImage?
    private var flashToken = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        AppNotifications.prepare()
        setupStatusItem()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(workFinished(_:)),
            name: Notification.Name("VanillaFinished"),
            object: nil
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = NSImage(named: "MenuBarIcon") ?? NSImage(systemSymbolName: "folder", accessibilityDescription: nil)
        icon?.isTemplate = true
        icon?.size = NSSize(width: 18, height: 18)
        baseIcon = icon
        item.button?.image = icon
        item.button?.imagePosition = .imageOnly

        let menu = NSMenu()
        let openItem = NSMenuItem(title: "Vanilla", action: #selector(openWindow), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.shared.terminate), keyEquivalent: "q"))
        item.menu = menu
        statusItem = item
    }

    @objc private func openWindow() {
        if let mainWindow {
            mainWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: AppConfig.preferencesWindowRect,
            styleMask: AppConfig.windowStyleMask,
            backing: .buffered,
            defer: false
        )
        window.title = AppConfig.windowTitle
        AppWindow.configure(window)
        window.contentView = NSHostingView(rootView: ContentView())
        window.center()
        mainWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func workFinished(_ notification: Notification) {
        let signal = notification.userInfo?["signal"] as? String ?? "success"
        if signal == "running" {
            showRunning()
        } else {
            blink(signal)
        }
    }

    private func showRunning() {
        flashToken += 1
        paint(.controlAccentColor)
    }

    private func blink(_ signal: String) {
        let color: NSColor
        switch signal {
        case "success": color = .systemGreen
        case "warning": color = .systemYellow
        default: color = .systemRed
        }
        flashToken += 1
        let token = flashToken
        paint(color)
        let steps: [(TimeInterval, Bool)] = [(0.16, false), (0.34, true), (1.15, false)]
        for step in steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + step.0) { [weak self] in
                guard let self, self.flashToken == token else { return }
                if step.1 {
                    self.paint(color)
                } else {
                    self.restoreIcon()
                }
            }
        }
    }

    private func paint(_ color: NSColor) {
        guard let button = statusItem?.button, let baseIcon else { return }
        button.image = MenuBarIcon.tinted(baseIcon, color: color)
        button.contentTintColor = color
    }

    private func restoreIcon() {
        statusItem?.button?.contentTintColor = nil
        statusItem?.button?.image = baseIcon
    }
}

enum AppWindow {
    static func configure(_ window: NSWindow) {
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.moveToActiveSpace]
        window.titlebarSeparatorStyle = .automatic
        if #available(macOS 26.0, *) {
            window.titlebarAppearsTransparent = true
            window.backgroundColor = .windowBackgroundColor
        }
    }
}

enum MenuBarIcon {
    static func tinted(_ image: NSImage, color: NSColor) -> NSImage {
        let result = NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
        result.isTemplate = false
        return result
    }
}
