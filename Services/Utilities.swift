//
//  Utilities.swift
//  Vanilla
//
//  Created by Lucas Radouch on 9/18/24.
//

import Foundation
import SwiftUI

enum AppLog {
    static let limit = 300

    static func load() -> [String] {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8), !text.isEmpty else { return [] }
        return Array(text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init).suffix(limit))
    }

    static func save(_ entries: [String]) {
        let kept = entries.suffix(limit).joined(separator: "\n")
        try? kept.write(to: fileURL, atomically: true, encoding: .utf8)
    }

    private static var fileURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "Vanilla", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("log.txt")
    }
}

struct Utilities {

    static func formatExampleName(_ name: String, separator: SeparatorOption, capitalization: CapitalizationOption) -> String {
        RenamingManager.formatName(
            name,
            separator: separator,
            capitalization: capitalization,
            preservingExtension: name.contains(".")
        )
    }

    // Moved deletionOptions() function
    static func deletionOptions(
        audioExtensions: [String],
        imageExtensions: [String],
        videoExtensions: [String],
        textExtensions: [String],
        otherExtensions: [String],
        deleteFileTypes: Binding<[String]>,
        useCustomFileTypes: Binding<Bool>
    ) -> some View {
        VStack(alignment: .leading) {
            Text("File Types to Delete")
                .font(.subheadline)
                .padding(.bottom, 5)

            HStack(alignment: .top, spacing: 20) {
                // Audio Extensions
                VStack(alignment: .leading) {
                    Text("Audio")
                    ForEach(audioExtensions, id: \.self) { ext in
                        Toggle(ext.uppercased(), isOn: Binding(get: {
                            deleteFileTypes.wrappedValue.contains(ext)
                        }, set: { isChecked in
                            toggleExtension(ext, isChecked: isChecked, deleteFileTypes: deleteFileTypes)
                        }))
                    }
                }

                // Image Extensions
                VStack(alignment: .leading) {
                    Text("Images")
                    ForEach(imageExtensions, id: \.self) { ext in
                        Toggle(ext.uppercased(), isOn: Binding(get: {
                            deleteFileTypes.wrappedValue.contains(ext)
                        }, set: { isChecked in
                            toggleExtension(ext, isChecked: isChecked, deleteFileTypes: deleteFileTypes)
                        }))
                    }
                }

                // Video Extensions
                VStack(alignment: .leading) {
                    Text("Video")
                    ForEach(videoExtensions, id: \.self) { ext in
                        Toggle(ext.uppercased(), isOn: Binding(get: {
                            deleteFileTypes.wrappedValue.contains(ext)
                        }, set: { isChecked in
                            toggleExtension(ext, isChecked: isChecked, deleteFileTypes: deleteFileTypes)
                        }))
                    }
                }

                // Text Extensions
                VStack(alignment: .leading) {
                    Text("Text")
                    ForEach(textExtensions, id: \.self) { ext in
                        Toggle(ext.uppercased(), isOn: Binding(get: {
                            deleteFileTypes.wrappedValue.contains(ext)
                        }, set: { isChecked in
                            toggleExtension(ext, isChecked: isChecked, deleteFileTypes: deleteFileTypes)
                        }))
                    }
                }

                // Other Extensions
                VStack(alignment: .leading) {
                    Text("Other")
                    ForEach(otherExtensions, id: \.self) { ext in
                        Toggle(ext.uppercased(), isOn: Binding(get: {
                            deleteFileTypes.wrappedValue.contains(ext)
                        }, set: { isChecked in
                            toggleExtension(ext, isChecked: isChecked, deleteFileTypes: deleteFileTypes)
                        }))
                    }
                }
            }
            .padding(.bottom, 10)

            // Custom User File Types Checkbox
            Toggle("Custom User File Types", isOn: useCustomFileTypes)
                .padding(.top, 10)
        }
        .padding(.top, 10)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    // Helper function to toggle extensions
    static func toggleExtension(_ ext: String, isChecked: Bool, deleteFileTypes: Binding<[String]>) {
        if isChecked {
            deleteFileTypes.wrappedValue.append(ext)
        } else {
            deleteFileTypes.wrappedValue.removeAll { $0 == ext }
        }
    }
}

// Helper extensions for converting between Array<String> and a comma-separated String
extension Array where Element == String {
    func asCommaSeparatedString() -> String {
        return self.joined(separator: ",")
    }

    static func fromCommaSeparatedString(_ string: String) -> [String] {
        return string.isEmpty ? [] : string.components(separatedBy: ",")
    }
}


// Enum definitions can stay here
enum SeparatorOption: String {
    case spaces = " "
    case dashes = "-"
    case underscores = "_"
    case noSpace = ""
}

enum CapitalizationOption: String {
    case lowercase
    case uppercase
    case titleCase
    case noChange
}

struct FileTypeCategory: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var extensions: [String]
    var selected: [String]
    var isCustom: Bool

    var summary: String {
        let chosen = extensions.filter { selected.contains($0) }
        if chosen.isEmpty { return "Keep all" }
        if chosen.count == extensions.count { return "Delete all" }
        return "Delete " + chosen.joined(separator: ", ")
    }

    var keepsAll: Bool { selected.isEmpty }
    var removesAll: Bool { !extensions.isEmpty && selected.count == extensions.count }
}

class FileTypeCatalog: ObservableObject {
    @Published var categories: [FileTypeCategory] = [] {
        didSet { save() }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: "fileTypeCategories"),
           var saved = try? JSONDecoder().decode([FileTypeCategory].self, from: data) {
            var carried = Set<String>()
            for category in saved where !category.isCustom && (Self.retiredIDs.contains(category.id) || !Self.builtIn.contains(where: { $0.id == category.id })) {
                carried.formUnion(category.selected)
            }
            saved.removeAll { category in
                !category.isCustom && !Self.builtIn.contains(where: { $0.id == category.id })
            }
            for builtin in Self.builtIn {
                if let index = saved.firstIndex(where: { $0.id == builtin.id }) {
                    var item = saved[index]
                    item.name = builtin.name
                    item.extensions = builtin.extensions
                    item.selected = item.selected.filter { builtin.extensions.contains($0) }
                    for ext in builtin.extensions where carried.contains(ext) && !item.selected.contains(ext) {
                        item.selected.append(ext)
                    }
                    saved[index] = item
                } else {
                    var item = builtin
                    item.selected = builtin.extensions.filter { carried.contains($0) }
                    saved.append(item)
                }
            }
            let custom = saved.filter(\.isCustom)
            categories = Self.builtIn.compactMap { builtin in saved.first(where: { $0.id == builtin.id }) } + custom
            save()
        } else {
            var seeded = Self.builtIn
            let legacy = Set(
                (UserDefaults.standard.string(forKey: "selectedFileTypes") ?? "")
                    .split(separator: ",")
                    .map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
                    .filter { !$0.isEmpty }
            )
            if !legacy.isEmpty {
                for index in seeded.indices {
                    seeded[index].selected = seeded[index].extensions.filter { legacy.contains($0) }
                }
            }
            categories = seeded
        }
    }

    var selectedExtensions: [String] {
        Array(Set(categories.flatMap(\.selected))).sorted()
    }

    func addCustom(name: String, extensions: [String]) {
        let cleaned = Self.normalize(extensions)
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty, !cleaned.isEmpty else { return }
        categories.append(
            FileTypeCategory(
                id: "custom-\(UUID().uuidString)",
                name: name.trimmingCharacters(in: .whitespaces),
                extensions: cleaned,
                selected: [],
                isCustom: true
            )
        )
    }

    func update(_ category: FileTypeCategory) {
        guard let index = categories.firstIndex(where: { $0.id == category.id }) else { return }
        categories[index] = category
    }

    func remove(_ category: FileTypeCategory) {
        categories.removeAll { $0.id == category.id && category.isCustom }
    }

    func replaceAll(_ imported: [FileTypeCategory]) {
        categories = imported
    }

    private func save() {
        if let data = try? JSONEncoder().encode(categories) {
            UserDefaults.standard.set(data, forKey: "fileTypeCategories")
        }
    }

    static func normalize(_ extensions: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for raw in extensions {
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let stripped = cleaned.hasPrefix(".") ? String(cleaned.dropFirst()) : cleaned
            guard !stripped.isEmpty, seen.insert(stripped).inserted else { continue }
            result.append(stripped)
        }
        return result
    }

    static let builtIn: [FileTypeCategory] = [
        category("audio", "Audio", ["aac", "aiff", "flac", "m4a", "mp3", "wav"]),
        category("image", "Image", ["bmp", "gif", "heic", "jpeg", "jpg", "png", "svg", "tif", "tiff", "webp"]),
        category("video", "Video", ["avi", "m4v", "mkv", "mov", "mp4"]),
        category("text", "Text", ["css", "csv", "doc", "docx", "html", "js", "json", "md", "pdf", "ppt", "pptx", "py", "rtf", "swift", "txt", "xls", "xlsx", "xml"]),
        category("apple", "Apple", ["key", "numbers", "pages", "rtfd"]),
        category("adobe", "Adobe", ["aep", "ai", "indd", "prproj", "psb", "psd", "xd"]),
        category("archives", "Archives", ["7z", "bz2", "gz", "iso", "rar", "tar", "tgz", "zip"]),
        category("installers", "Installers", ["apk", "deb", "dmg", "exe", "msi", "pkg", "rpm"])
    ]

    private static let retiredIDs: Set<String> = ["documents", "web", "code", "music", "fonts"]

    private static func category(_ id: String, _ name: String, _ extensions: [String]) -> FileTypeCategory {
        FileTypeCategory(id: id, name: name, extensions: extensions, selected: [], isCustom: false)
    }
}

struct VanillaProfile: Codable {
    var categories: [FileTypeCategory]
    var folderSeparator: String
    var folderCapitalization: String
    var fileSeparator: String
    var fileCapitalization: String
    var renameFolders: Bool
    var renameFiles: Bool
    var backupDeletedFiles: Bool
    var deleteEmptyFolders: Bool
    var replaceFolderSymbols: Bool
    var playSounds: Bool
    var soundVolume: Double
    var showNotifications: Bool

    enum CodingKeys: String, CodingKey {
        case categories, folderSeparator, folderCapitalization, fileSeparator, fileCapitalization
        case renameFolders, renameFiles, backupDeletedFiles, deleteEmptyFolders, replaceFolderSymbols
        case playSounds, soundVolume, showNotifications
    }

    init(categories: [FileTypeCategory], folderSeparator: String, folderCapitalization: String, fileSeparator: String, fileCapitalization: String, renameFolders: Bool, renameFiles: Bool, backupDeletedFiles: Bool, deleteEmptyFolders: Bool, replaceFolderSymbols: Bool, playSounds: Bool, soundVolume: Double, showNotifications: Bool) {
        self.categories = categories
        self.folderSeparator = folderSeparator
        self.folderCapitalization = folderCapitalization
        self.fileSeparator = fileSeparator
        self.fileCapitalization = fileCapitalization
        self.renameFolders = renameFolders
        self.renameFiles = renameFiles
        self.backupDeletedFiles = backupDeletedFiles
        self.deleteEmptyFolders = deleteEmptyFolders
        self.replaceFolderSymbols = replaceFolderSymbols
        self.playSounds = playSounds
        self.soundVolume = soundVolume
        self.showNotifications = showNotifications
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        categories = try container.decode([FileTypeCategory].self, forKey: .categories)
        folderSeparator = try container.decode(String.self, forKey: .folderSeparator)
        folderCapitalization = try container.decode(String.self, forKey: .folderCapitalization)
        fileSeparator = try container.decode(String.self, forKey: .fileSeparator)
        fileCapitalization = try container.decode(String.self, forKey: .fileCapitalization)
        renameFolders = try container.decode(Bool.self, forKey: .renameFolders)
        renameFiles = try container.decode(Bool.self, forKey: .renameFiles)
        backupDeletedFiles = try container.decodeIfPresent(Bool.self, forKey: .backupDeletedFiles) ?? false
        deleteEmptyFolders = try container.decodeIfPresent(Bool.self, forKey: .deleteEmptyFolders) ?? false
        replaceFolderSymbols = try container.decodeIfPresent(Bool.self, forKey: .replaceFolderSymbols) ?? false
        playSounds = try container.decode(Bool.self, forKey: .playSounds)
        soundVolume = try container.decode(Double.self, forKey: .soundVolume)
        showNotifications = try container.decode(Bool.self, forKey: .showNotifications)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(categories, forKey: .categories)
        try container.encode(folderSeparator, forKey: .folderSeparator)
        try container.encode(folderCapitalization, forKey: .folderCapitalization)
        try container.encode(fileSeparator, forKey: .fileSeparator)
        try container.encode(fileCapitalization, forKey: .fileCapitalization)
        try container.encode(renameFolders, forKey: .renameFolders)
        try container.encode(renameFiles, forKey: .renameFiles)
        try container.encode(backupDeletedFiles, forKey: .backupDeletedFiles)
        try container.encode(deleteEmptyFolders, forKey: .deleteEmptyFolders)
        try container.encode(replaceFolderSymbols, forKey: .replaceFolderSymbols)
        try container.encode(playSounds, forKey: .playSounds)
        try container.encode(soundVolume, forKey: .soundVolume)
        try container.encode(showNotifications, forKey: .showNotifications)
    }
}

enum ProfileResult {
    case success
    case cancelled
    case failed
}

enum VanillaProfiles {
    static func export(catalog: FileTypeCatalog) -> ProfileResult {
        let defaults = UserDefaults.standard
        let profile = VanillaProfile(
            categories: catalog.categories,
            folderSeparator: defaults.string(forKey: "folderSeparator") ?? SeparatorOption.spaces.rawValue,
            folderCapitalization: defaults.string(forKey: "folderCapitalization") ?? CapitalizationOption.noChange.rawValue,
            fileSeparator: defaults.string(forKey: "fileSeparator") ?? SeparatorOption.spaces.rawValue,
            fileCapitalization: defaults.string(forKey: "fileCapitalization") ?? CapitalizationOption.noChange.rawValue,
            renameFolders: defaults.object(forKey: "renameFolders") as? Bool ?? true,
            renameFiles: defaults.object(forKey: "renameFiles") as? Bool ?? true,
            backupDeletedFiles: false,
            deleteEmptyFolders: defaults.object(forKey: "deleteEmptyFolders") as? Bool ?? false,
            replaceFolderSymbols: defaults.object(forKey: "replaceFolderSymbols") as? Bool ?? false,
            playSounds: defaults.object(forKey: "playSounds") as? Bool ?? true,
            soundVolume: defaults.object(forKey: "soundVolume") as? Double ?? 50,
            showNotifications: defaults.object(forKey: "showNotifications") as? Bool ?? true
        )
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "vanilla_profile.json"
        panel.prompt = "Export"
        guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(profile).write(to: url)
            return .success
        } catch {
            return .failed
        }
    }

    static func importProfile(into catalog: FileTypeCatalog) -> ProfileResult {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Import"
        guard panel.runModal() == .OK, let url = panel.url else { return .cancelled }
        do {
            let profile = try JSONDecoder().decode(VanillaProfile.self, from: Data(contentsOf: url))
            let defaults = UserDefaults.standard
            defaults.set(profile.folderSeparator, forKey: "folderSeparator")
            defaults.set(profile.folderCapitalization, forKey: "folderCapitalization")
            defaults.set(profile.fileSeparator, forKey: "fileSeparator")
            defaults.set(profile.fileCapitalization, forKey: "fileCapitalization")
            defaults.set(profile.renameFolders, forKey: "renameFolders")
            defaults.set(profile.renameFiles, forKey: "renameFiles")
            defaults.set(profile.deleteEmptyFolders, forKey: "deleteEmptyFolders")
            defaults.set(profile.replaceFolderSymbols, forKey: "replaceFolderSymbols")
            defaults.set(false, forKey: "backupDeletedFiles")
            defaults.set(profile.playSounds, forKey: "playSounds")
            defaults.set(profile.soundVolume, forKey: "soundVolume")
            defaults.set(profile.showNotifications, forKey: "showNotifications")
            catalog.replaceAll(profile.categories)
            return .success
        } catch {
            return .failed
        }
    }
}
