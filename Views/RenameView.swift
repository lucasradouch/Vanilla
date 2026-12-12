//
//  RenameView.swift
//  Vanilla
//
//  Created by Lucas Radouch on 9/17/24.
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct RenameView: View {
    @Binding var logs: [String]
    @EnvironmentObject private var catalog: FileTypeCatalog

    @State private var selectedFolderURL: URL?
    @State private var isDropTargeted = false
    @State private var isRunning = false
    @State private var activeAlert: CleanupAlert?
    @State private var editingCategory: FileTypeCategory?
    @State private var showingAddCategory = false
    @State private var categoryToDelete: FileTypeCategory?
    @State private var renameSettings: RenameKind?
    @State private var previewPlan: CleanupPlan?

    @AppStorage("renameFolders") private var renameFolders = true
    @AppStorage("renameFiles") private var renameFiles = true
    @AppStorage("deleteEmptyFolders") private var deleteEmptyFolders = false
    @AppStorage("replaceFolderSymbols") private var replaceFolderSymbols = false
    @AppStorage("folderSeparator") private var folderSeparatorRawValue: String = SeparatorOption.spaces.rawValue
    @AppStorage("folderCapitalization") private var folderCapitalizationRawValue: String = CapitalizationOption.noChange.rawValue
    @AppStorage("fileSeparator") private var fileSeparatorRawValue: String = SeparatorOption.spaces.rawValue
    @AppStorage("fileCapitalization") private var fileCapitalizationRawValue: String = CapitalizationOption.noChange.rawValue
    @AppStorage("playSounds") private var playSounds = true
    @AppStorage("showNotifications") private var showNotifications = true

    private var folderSeparator: SeparatorOption {
        SeparatorOption(rawValue: folderSeparatorRawValue) ?? .spaces
    }
    private var folderCapitalization: CapitalizationOption {
        CapitalizationOption(rawValue: folderCapitalizationRawValue) ?? .noChange
    }
    private var fileSeparator: SeparatorOption {
        SeparatorOption(rawValue: fileSeparatorRawValue) ?? .spaces
    }
    private var fileCapitalization: CapitalizationOption {
        CapitalizationOption(rawValue: fileCapitalizationRawValue) ?? .noChange
    }

    private var hasDeletions: Bool {
        !catalog.selectedExtensions.isEmpty
    }

    private var canApply: Bool {
        selectedFolderURL != nil && !isRunning && (renameFolders || renameFiles || hasDeletions || deleteEmptyFolders)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                folderSection
                renameSection
            }

            if catalog.categories.isEmpty {
                Text("No file types yet.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(catalog.categories) { category in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(statusColor(for: category))
                                .frame(width: 8, height: 8)
                            Text(category.name)
                                .lineLimit(1)
                                .frame(width: 110, alignment: .leading)
                            Button {
                                editingCategory = category
                            } label: {
                                Image(systemName: "gearshape")
                            }
                            .buttonStyle(PlainButtonStyle())
                            .help("Choose file types")
                            Text(category.summary)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .help(category.summary)
                            Spacer(minLength: 8)
                            if category.isCustom {
                                Button {
                                    categoryToDelete = category
                                    activeAlert = .remove
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundColor(.red)
                                }
                                .buttonStyle(PlainButtonStyle())
                                .help("Remove category")
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            HStack {
                Button {
                    showingAddCategory = true
                } label: {
                    Image(systemName: "plus")
                }
                .help("Add file type")
                Spacer()
                Button(isRunning ? "Working…" : "Apply") {
                    presentPreview()
                }
                .disabled(!canApply)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .alert(item: $activeAlert) { alert in
            switch alert {
            case .missing:
                return Alert(
                    title: Text("Folder not available"),
                    message: Text("Choose a folder that is still on this Mac."),
                    dismissButton: .default(Text("OK"))
                )
            case .remove:
                return Alert(
                    title: Text("Remove Category"),
                    message: Text("Remove this custom file type?"),
                    primaryButton: .destructive(Text("Remove")) {
                        if let categoryToDelete {
                            catalog.remove(categoryToDelete)
                        }
                    },
                    secondaryButton: .cancel()
                )
            }
        }
        .sheet(item: $previewPlan) { plan in
            CleanupPreviewSheet(plan: plan) {
                runCleanup()
            }
        }
        .sheet(item: $editingCategory) { category in
            FileTypeEditor(category: category) { updated in
                catalog.update(updated)
            }
        }
        .sheet(isPresented: $showingAddCategory) {
            AddFileTypeSheet { name, extensions in
                catalog.addCustom(name: name, extensions: extensions)
            }
        }
        .sheet(item: $renameSettings) { kind in
            RenameOptionsSheet(kind: kind)
        }
    }

    private var folderSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Folder")
                .font(.headline)
            Text(selectedFolderURL?.lastPathComponent ?? "Drop a folder here")
                .lineLimit(1)
            Text(selectedFolderURL?.path ?? "Or choose one.")
                .font(.callout)
                .foregroundColor(.secondary)
                .lineLimit(2)
                .truncationMode(.middle)
            Button("Choose Folder") {
                selectFolder()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
        .background(isDropTargeted ? Color.accentColor.opacity(0.12) : Color.gray.opacity(0.08))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(isDropTargeted ? Color.accentColor : Color.gray.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5]))
        )
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers)
        }
    }

    private var renameSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Options")
                .font(.headline)
            renameRow(title: "Folders", isOn: $renameFolders, example: formattedExampleFolderName(), kind: .folders)
            renameRow(title: "Files", isOn: $renameFiles, example: formattedExampleFileName(), kind: .files)
        }
        .padding(12)
        .frame(width: 250, alignment: .leading)
        .background(Color.gray.opacity(0.08))
        .cornerRadius(8)
    }

    private func renameRow(title: String, isOn: Binding<Bool>, example: String, kind: RenameKind) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Toggle(title, isOn: isOn)
                Spacer()
                Button {
                    renameSettings = kind
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(PlainButtonStyle())
                .help("Options")
            }
            Text(isOn.wrappedValue ? example : "Off")
                .font(.callout)
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }

    private func statusColor(for category: FileTypeCategory) -> Color {
        if category.keepsAll { return .green }
        if category.removesAll { return .red }
        return .yellow
    }

    private func formattedExampleFolderName() -> String {
        RenamingManager.formatName("hello.world", separator: folderSeparator, capitalization: folderCapitalization, preservingExtension: false, replacingSymbols: replaceFolderSymbols)
    }

    private func formattedExampleFileName() -> String {
        RenamingManager.formatName("example_file.txt", separator: fileSeparator, capitalization: fileCapitalization, preservingExtension: true)
    }

    private func selectFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        if panel.runModal() == .OK {
            selectedFolderURL = panel.url
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            var url: URL?
            if let data = item as? Data {
                url = URL(dataRepresentation: data, relativeTo: nil)
                if url == nil, let string = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) {
                    url = string.hasPrefix("file:") ? URL(string: string) : URL(fileURLWithPath: string)
                }
            } else if let found = item as? URL {
                url = found
            } else if let found = item as? NSURL {
                url = found as URL
            } else {
                url = nil
            }
            guard let url else { return }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else { return }
            DispatchQueue.main.async {
                selectedFolderURL = url
            }
        }
        return true
    }

    private func makeRequest(_ folderURL: URL) -> CleanupRequest {
        CleanupRequest(
            root: folderURL,
            renameFolders: renameFolders,
            renameFiles: renameFiles,
            deleteFiles: hasDeletions,
            backupDeletedFiles: false,
            folderSeparator: folderSeparator,
            folderCapitalization: folderCapitalization,
            fileSeparator: fileSeparator,
            fileCapitalization: fileCapitalization,
            deleteExtensions: catalog.selectedExtensions,
            deleteEmptyFolders: deleteEmptyFolders,
            replaceFolderSymbols: replaceFolderSymbols
        )
    }

    private func presentPreview() {
        guard let folderURL = selectedFolderURL else { return }
        switch Cleanup.preview(makeRequest(folderURL)) {
        case .failure:
            activeAlert = .missing
        case .success(let plan):
            previewPlan = plan
        }
    }

    private func runCleanup() {
        guard let folderURL = selectedFolderURL else { return }
        let request = makeRequest(folderURL)
        let soundsOn = playSounds
        let notify = showNotifications
        let folderName = folderURL.lastPathComponent
        isRunning = true
        NotificationCenter.default.post(name: Notification.Name("VanillaFinished"), object: nil, userInfo: ["signal": "running"])
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome = Cleanup.apply(request)
            let failed = outcome.lines.contains { $0.contains("Could not") }
            let unchanged = !failed && outcome.lines.allSatisfy { $0.contains("No changes needed") }
            let signal = failed ? "failure" : (unchanged ? "warning" : "success")
            DispatchQueue.main.async {
                selectedFolderURL = outcome.root
                logs.append(contentsOf: outcome.lines)
                if soundsOn {
                    SystemFeedback.play(success: !failed)
                }
                AppNotifications.post(
                    enabled: notify,
                    title: failed ? "Cleanup failed" : "Cleanup finished",
                    body: folderName
                )
                NotificationCenter.default.post(name: Notification.Name("VanillaFinished"), object: nil, userInfo: ["signal": signal])
                isRunning = false
            }
        }
    }
}

enum CleanupAlert: Identifiable {
    case missing
    case remove
    var id: String { self == .missing ? "missing" : "remove" }
}

struct CleanupPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let plan: CleanupPlan
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preview")
                .font(.headline)
            Text("Nothing changes until you confirm.")
                .font(.callout)
                .foregroundColor(.secondary)
            List {
                Section(header: Text(renameHeading)) {
                    if plan.renameLines.isEmpty {
                        Text("None")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(plan.renameLines) { line in
                            PreviewChangeRow(line: line)
                        }
                    }
                }
                Section(header: Text(trashHeading)) {
                    if plan.trashLines.isEmpty {
                        Text("None")
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(plan.trashLines) { line in
                            PreviewChangeRow(line: line)
                        }
                    }
                }
            }
            .listStyle(.inset)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Confirm") {
                    dismiss()
                    onConfirm()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 560, height: 480)
    }

    private var renameHeading: String {
        if plan.renameCount == 1 { return "1 rename" }
        return "\(plan.renameCount) renames"
    }

    private var trashHeading: String {
        let files = plan.trashedFiles
        let folders = plan.trashedFolders
        if files == 0 && folders == 0 { return "No files moved to the Trash" }
        var parts: [String] = []
        if files == 1 { parts.append("1 file") }
        else if files > 1 { parts.append("\(files) files") }
        if folders == 1 { parts.append("1 empty folder") }
        else if folders > 1 { parts.append("\(folders) empty folders") }
        return parts.joined(separator: " and ") + " moved to the Trash"
    }
}

struct PreviewChangeRow: View {
    let line: PreviewLine

    var body: some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: CGFloat(line.depth) * 16, height: 1)
            Image(systemName: line.isDirectory ? "folder" : "doc")
                .foregroundColor(.secondary)
            Text(line.name)
                .lineLimit(1)
            if let old = line.previousName {
                Text(old)
                    .strikethrough()
                    .font(.callout)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            } else if line.removesFolder {
                Text("empty")
                    .font(.callout)
                    .foregroundColor(.secondary)
            }
        }
    }
}

enum RenameKind: String, Identifiable {
    case folders
    case files
    var id: String { rawValue }
}

struct RenameOptionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let kind: RenameKind

    @AppStorage("folderSeparator") private var folderSeparatorRawValue: String = SeparatorOption.spaces.rawValue
    @AppStorage("folderCapitalization") private var folderCapitalizationRawValue: String = CapitalizationOption.noChange.rawValue
    @AppStorage("fileSeparator") private var fileSeparatorRawValue: String = SeparatorOption.spaces.rawValue
    @AppStorage("fileCapitalization") private var fileCapitalizationRawValue: String = CapitalizationOption.noChange.rawValue
    @AppStorage("deleteEmptyFolders") private var deleteEmptyFolders = false
    @AppStorage("replaceFolderSymbols") private var replaceFolderSymbols = false

    private var separator: Binding<String> {
        kind == .folders ? $folderSeparatorRawValue : $fileSeparatorRawValue
    }
    private var capitalization: Binding<String> {
        kind == .folders ? $folderCapitalizationRawValue : $fileCapitalizationRawValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(kind == .folders ? "Folder Options" : "File Options")
                .font(.headline)
            Picker("Separator", selection: separator) {
                Text("Spaces").tag(SeparatorOption.spaces.rawValue)
                Text("Dashes").tag(SeparatorOption.dashes.rawValue)
                Text("Underscores").tag(SeparatorOption.underscores.rawValue)
                Text("No Space").tag(SeparatorOption.noSpace.rawValue)
            }
            .pickerStyle(.menu)
            Picker("Capitalization", selection: capitalization) {
                Text("All Lowercase").tag(CapitalizationOption.lowercase.rawValue)
                Text("All Uppercase").tag(CapitalizationOption.uppercase.rawValue)
                Text("Title Case").tag(CapitalizationOption.titleCase.rawValue)
                Text("No Change").tag(CapitalizationOption.noChange.rawValue)
            }
            .pickerStyle(.menu)
            if kind == .folders {
                Toggle("Replace symbols", isOn: $replaceFolderSymbols)
                Toggle("Delete empty folders", isOn: $deleteEmptyFolders)
            }
            Text(example)
                .font(.callout)
                .foregroundColor(.secondary)
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private var example: String {
        let separator = SeparatorOption(rawValue: separator.wrappedValue) ?? .spaces
        let capitalization = CapitalizationOption(rawValue: capitalization.wrappedValue) ?? .noChange
        let sample = kind == .folders ? "hello.world" : "example_file.txt"
        let formatted = RenamingManager.formatName(
            sample,
            separator: separator,
            capitalization: capitalization,
            preservingExtension: kind == .files,
            replacingSymbols: kind == .folders && replaceFolderSymbols
        )
        return "Example: \(formatted)"
    }
}

struct FileTypeEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var category: FileTypeCategory
    let onSave: (FileTypeCategory) -> Void

    init(category: FileTypeCategory, onSave: @escaping (FileTypeCategory) -> Void) {
        _category = State(initialValue: category)
        self.onSave = onSave
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(category.name)
                .font(.headline)
            HStack {
                Button("Select All") {
                    category.selected = category.extensions
                }
                Button("Select None") {
                    category.selected = []
                }
                Spacer()
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(category.extensions, id: \.self) { ext in
                        Toggle(ext, isOn: Binding(
                            get: { category.selected.contains(ext) },
                            set: { isOn in
                                if isOn {
                                    if !category.selected.contains(ext) { category.selected.append(ext) }
                                } else {
                                    category.selected.removeAll { $0 == ext }
                                }
                            }
                        ))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer()
                Button("Done") {
                    onSave(category)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 320, height: 420)
    }
}

struct AddFileTypeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var extensions = ""
    let onAdd: (String, [String]) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New File Type")
                .font(.headline)
            TextField("Name", text: $name)
            TextField("Extensions, separated by commas", text: $extensions)
            HStack {
                Button("Cancel") { dismiss() }
                Spacer()
                Button("Add") {
                    let parts = extensions.split(separator: ",").map(String.init)
                    onAdd(name, parts)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || extensions.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 360)
    }
}
