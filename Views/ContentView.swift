//
//  ContentView.swift
//  Vanilla
//
//  Created by Lucas Radouch on 9/17/24.
//

import SwiftUI

struct ContentView: View {
    @State private var logs: [String] = AppLog.load()
    @StateObject private var catalog = FileTypeCatalog()

    var body: some View {
        TabView {
            RenameView(logs: $logs)
                .environmentObject(catalog)
                .tabItem {
                    Label("Clean", systemImage: "folder")
                }

            LogView(logs: $logs)
                .tabItem {
                    Label("Log", systemImage: "list.bullet.rectangle")
                }

            SettingsView()
                .environmentObject(catalog)
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }

            InfoView()
                .tabItem {
                    Label("Info", systemImage: "info.circle")
                }
        }
        .onChange(of: logs) { _, updated in
            AppLog.save(updated)
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
