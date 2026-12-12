//
//  InfoView.swift
//  Vanilla
//
//  Created by Lucas Radouch on 9/18/24.
//

import SwiftUI

struct InfoView: View {
    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.2"
        return "Version \(version)"
    }

    var body: some View {
        VStack(spacing: 0) {
            Image("MenuBarIcon")
                .resizable()
                .interpolation(.high)
                .renderingMode(.template)
                .aspectRatio(contentMode: .fit)
                .frame(width: 88, height: 88)
                .foregroundColor(.primary)
                .padding(.top, 28)
                .accessibilityLabel("Vanilla")

            Text("Vanilla")
                .font(.title)
                .padding(.top, 20)
            Text(versionText)
                .foregroundColor(.secondary)
                .padding(.top, 6)
            Text("Built by Lucas Radouch")
                .padding(.top, 4)

            Text("Vanilla is a folder and file organization tool for macOS.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal, 48)
                .padding(.top, 20)

            Text("© \(String(Calendar.current.component(.year, from: Date())))")
                .foregroundColor(.secondary)
                .padding(.top, 16)

            Spacer()

            Image(systemName: "questionmark.circle")
                .font(.system(size: 22))
                .foregroundColor(Color.blue)
                .contentShape(Rectangle())
                .onTapGesture {
                    if let url = URL(string: "https://lucasradouch.com/vanilla") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .help("lucasradouch.com/vanilla")
                .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(20)
    }
}

struct InfoView_Previews: PreviewProvider {
    static var previews: some View {
        InfoView()
    }
}
