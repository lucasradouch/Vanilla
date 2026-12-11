//
//  LogView.swift
//  Vanilla
//
//  Created by Lucas Radouch on 9/17/24.
//

import SwiftUI

struct LogView: View {
    @Binding var logs: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if logs.isEmpty {
                Text("No entries yet.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(logs, id: \.self) { log in
                    Text(log)
                        .lineLimit(2)
                }
            }

            HStack {
                Button("Clear") {
                    logs.removeAll()
                }
                .disabled(logs.isEmpty)
                Spacer()
            }
        }
        .padding(20)
    }
}

struct LogView_Previews: PreviewProvider {
    static var previews: some View {
        LogView(logs: .constant([]))
    }
}
