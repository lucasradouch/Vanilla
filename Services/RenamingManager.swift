//
//  RenamingManager.swift
//  Vanilla
//
//  Created by Lucas Radouch on 9/18/24.
//

import AppKit
import Foundation
import UserNotifications

struct RenamingManager {

    static func formatName(
        _ name: String,
        separator: SeparatorOption,
        capitalization: CapitalizationOption,
        preservingExtension: Bool,
        replacingSymbols: Bool = false
    ) -> String {
        let nsName = name as NSString
        let ext = preservingExtension ? nsName.pathExtension : ""
        let base = (preservingExtension && !ext.isEmpty) ? nsName.deletingPathExtension : name
        var splitSet = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "_-"))
        if replacingSymbols {
            splitSet.formUnion(.punctuationCharacters)
            splitSet.formUnion(.symbols)
        }
        let words = base
            .components(separatedBy: splitSet)
            .filter { !$0.isEmpty }
        guard !words.isEmpty else { return name }

        let cased: [String]
        switch capitalization {
        case .lowercase:
            cased = words.map { $0.lowercased() }
        case .uppercase:
            cased = words.map { $0.uppercased() }
        case .titleCase:
            cased = words.map { $0.localizedCapitalized }
        case .noChange:
            cased = words
        }

        let formatted = cased.joined(separator: separator.rawValue)
        guard !ext.isEmpty else { return formatted }
        let casedExtension: String
        switch capitalization {
        case .lowercase, .titleCase:
            casedExtension = ext.lowercased()
        case .uppercase:
            casedExtension = ext.uppercased()
        case .noChange:
            casedExtension = ext
        }
        return "\(formatted).\(casedExtension)"
    }
}

struct CleanupRequest {
    let root: URL
    let renameFolders: Bool
    let renameFiles: Bool
    let deleteFiles: Bool
    let backupDeletedFiles: Bool
    let folderSeparator: SeparatorOption
    let folderCapitalization: CapitalizationOption
    let fileSeparator: SeparatorOption
    let fileCapitalization: CapitalizationOption
    let deleteExtensions: [String]
    let deleteEmptyFolders: Bool
    let replaceFolderSymbols: Bool
}

struct CleanupOutcome {
    var lines: [String]
    var root: URL
}

enum SystemFeedback {
    static func play(success: Bool, volume: Float = 1) {
        let name = success ? "Glass" : "Basso"
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        sound.volume = min(max(volume, 0), 1)
        sound.play()
    }
}

enum NotificationAccess {
    case allowed
    case blocked
    case notDetermined
}

private final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresenter()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }
}

enum AppNotifications {
    static func prepare() {
        UNUserNotificationCenter.current().delegate = NotificationPresenter.shared
    }

    static func post(enabled: Bool, title: String, body: String) {
        guard enabled else { return }
        prepare()
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            let deliver = {
                let content = UNMutableNotificationContent()
                content.title = title
                content.body = body
                center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
            }
            switch access(from: settings) {
            case .allowed:
                deliver()
            case .notDetermined:
                DispatchQueue.main.async {
                    requestAccess { updated in
                        if updated == .allowed { deliver() }
                    }
                }
            case .blocked:
                break
            }
        }
    }

    static func requestAccess(completion: ((NotificationAccess) -> Void)? = nil) {
        let work = {
            prepare()
            let center = UNUserNotificationCenter.current()
            center.getNotificationSettings { settings in
                if access(from: settings) == .allowed {
                    DispatchQueue.main.async { completion?(.allowed) }
                    return
                }
                DispatchQueue.main.async {
                    let previous = NSApp.activationPolicy()
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                    center.requestAuthorization(options: [.alert, .sound]) { _, _ in
                        DispatchQueue.main.async {
                            if previous != .regular {
                                NSApp.setActivationPolicy(previous)
                            }
                            center.getNotificationSettings { updated in
                                let result = access(from: updated)
                                DispatchQueue.main.async { completion?(result) }
                            }
                        }
                    }
                }
            }
        }
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    static func askToEnable(completion: ((NotificationAccess) -> Void)? = nil) {
        currentAccess { before in
            if before == .allowed {
                openSystemSettings()
                completion?(.allowed)
                return
            }
            requestAccess { after in
                if after != .allowed {
                    openSystemSettings()
                }
                completion?(after)
            }
        }
    }

    static func currentAccess(completion: @escaping (NotificationAccess) -> Void) {
        prepare()
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async { completion(access(from: settings)) }
        }
    }

    static func access(from settings: UNNotificationSettings) -> NotificationAccess {
        if settings.authorizationStatus == .denied {
            return .blocked
        }
        let visible = settings.alertSetting == .enabled
            || settings.notificationCenterSetting == .enabled
            || settings.lockScreenSetting == .enabled
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return visible ? .allowed : .blocked
        case .notDetermined:
            return visible ? .allowed : .notDetermined
        case .denied:
            return .blocked
        @unknown default:
            return visible ? .allowed : .notDetermined
        }
    }

    static func openSystemSettings() {
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        let encoded = bundleID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? bundleID
        let candidates = [
            "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(encoded)",
            "x-apple.systempreferences:com.apple.preference.notifications?id=\(encoded)",
            "x-apple.systempreferences:com.apple.Notifications-Settings.extension"
        ]
        for candidate in candidates {
            guard let url = URL(string: candidate) else { continue }
            if NSWorkspace.shared.open(url) { return }
        }
    }
}

struct PreviewNode: Identifiable {
    let id = UUID()
    var name: String
    var isDirectory: Bool
    var children: [PreviewNode]?
    var renamedFrom: String?
    var trashed = false
}

struct PreviewLine: Identifiable {
    let id = UUID()
    var depth: Int
    var name: String
    var previousName: String?
    var isDirectory: Bool
    var removesFolder = false
}

enum PreviewFailure: Error {
    case missingFolder
}

struct CleanupPlan: Identifiable {
    let id = UUID()
    var renameLines: [PreviewLine]
    var trashLines: [PreviewLine]
    var renameCount: Int
    var trashedFiles: Int
    var trashedFolders: Int
}

enum Cleanup {
    static let backupFolderName = "Vanilla Backup"

    static func preview(_ request: CleanupRequest) -> Result<CleanupPlan, PreviewFailure> {
        let fileManager = FileManager.default
        guard directoryExists(request.root, fileManager: fileManager) else { return .failure(.missingFolder) }
        var root = readNode(url: request.root, fileManager: fileManager)
        planNode(&root, request: request, isRoot: true, fileManager: fileManager, rootURL: request.root)
        let counts = countChanges(root)
        var renames = renameLines(root, depth: -1)
        if root.renamedFrom != nil {
            renames.insert(PreviewLine(depth: 0, name: root.name, previousName: root.renamedFrom, isDirectory: true), at: 0)
            for index in renames.indices where index > 0 {
                renames[index].depth += 1
            }
        }
        return .success(CleanupPlan(
            renameLines: renames,
            trashLines: trashLines(root, depth: -1),
            renameCount: counts.renames,
            trashedFiles: counts.files,
            trashedFolders: counts.folders
        ))
    }

    static func apply(_ request: CleanupRequest) -> CleanupOutcome {
        let fileManager = FileManager.default
        var lines: [String] = []
        var currentRoot = request.root

        guard directoryExists(request.root, fileManager: fileManager) else {
            return CleanupOutcome(
                lines: [stamp("Could not read \(request.root.lastPathComponent). That folder is not available.")],
                root: request.root
            )
        }

        guard let enumerator = fileManager.enumerator(
            at: request.root,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return CleanupOutcome(lines: [stamp("Could not read \(request.root.lastPathComponent).")], root: request.root)
        }

        var items: [(url: URL, isDirectory: Bool)] = []
        while let url = enumerator.nextObject() as? URL {
            if url.lastPathComponent == backupFolderName {
                enumerator.skipDescendants()
                continue
            }
            let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            items.append((url, isDirectory))
        }

        if request.deleteFiles {
            let extensions = Set(request.deleteExtensions.map { $0.lowercased() })
            if extensions.isEmpty {
                lines.append(stamp("No file types selected for deletion."))
            } else {
                for item in items where !item.isDirectory {
                    let ext = item.url.pathExtension.lowercased()
                    guard extensions.contains(ext) else { continue }
                    if request.backupDeletedFiles {
                        do {
                            try copyIntoBackup(item.url, root: request.root)
                            lines.append(stamp("Backed up \(item.url.lastPathComponent)."))
                        } catch {
                            lines.append(stamp("Could not back up \(item.url.lastPathComponent): \(error.localizedDescription)"))
                            continue
                        }
                    }
                    do {
                        try fileManager.trashItem(at: item.url, resultingItemURL: nil)
                        lines.append(stamp("Moved \(item.url.lastPathComponent) to the Trash."))
                    } catch {
                        lines.append(stamp("Could not trash \(item.url.lastPathComponent): \(error.localizedDescription)"))
                    }
                }
            }
        }

        if request.deleteEmptyFolders {
            removeEmptyFolders(under: currentRoot, fileManager: fileManager, lines: &lines)
        }

        struct PlannedRename {
            let source: URL
            let destination: URL
            let depth: Int
        }

        var renames: [PlannedRename] = []
        for item in items {
            if item.isDirectory {
                guard request.renameFolders else { continue }
            } else {
                guard request.renameFiles else { continue }
            }
            guard fileManager.fileExists(atPath: item.url.path) else { continue }

            let newName = RenamingManager.formatName(
                item.url.lastPathComponent,
                separator: item.isDirectory ? request.folderSeparator : request.fileSeparator,
                capitalization: item.isDirectory ? request.folderCapitalization : request.fileCapitalization,
                preservingExtension: !item.isDirectory,
                replacingSymbols: item.isDirectory && request.replaceFolderSymbols
            )
            guard newName != item.url.lastPathComponent else { continue }
            let destination = item.url.deletingLastPathComponent().appendingPathComponent(newName)
            renames.append(PlannedRename(source: item.url, destination: destination, depth: item.url.pathComponents.count))
        }

        if request.renameFolders {
            let newName = RenamingManager.formatName(
                request.root.lastPathComponent,
                separator: request.folderSeparator,
                capitalization: request.folderCapitalization,
                preservingExtension: false,
                replacingSymbols: request.replaceFolderSymbols
            )
            if newName != request.root.lastPathComponent {
                let destination = request.root.deletingLastPathComponent().appendingPathComponent(newName)
                renames.append(PlannedRename(source: request.root, destination: destination, depth: request.root.pathComponents.count))
            }
        }

        renames.sort { $0.depth > $1.depth }
        var claimed = Set<String>()
        for rename in renames {
            guard fileManager.fileExists(atPath: rename.source.path) else { continue }
            let caseOnly = isCaseOnlyChange(from: rename.source, to: rename.destination)
            if !caseOnly && (fileManager.fileExists(atPath: rename.destination.path) || claimed.contains(rename.destination.path)) {
                lines.append(stamp("Skipped \(rename.source.lastPathComponent). \(rename.destination.lastPathComponent) already exists."))
                continue
            }
            do {
                try moveItem(from: rename.source, to: rename.destination, fileManager: fileManager)
                claimed.insert(rename.destination.path)
                if rename.source.standardizedFileURL.path == currentRoot.standardizedFileURL.path {
                    currentRoot = rename.destination
                }
                lines.append(stamp("Renamed \(rename.source.lastPathComponent) to \(rename.destination.lastPathComponent)."))
            } catch {
                lines.append(stamp("Could not rename \(rename.source.lastPathComponent): \(error.localizedDescription)"))
            }
        }

        if lines.isEmpty {
            lines.append(stamp("No changes needed."))
        }
        return CleanupOutcome(lines: lines, root: currentRoot)
    }

    private static func directoryExists(_ url: URL, fileManager: FileManager) -> Bool {
        var isDirectory: ObjCBool = false
        return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    private static func readNode(url: URL, fileManager: FileManager) -> PreviewNode {
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        let isDirectory = values?.isDirectory ?? false
        let isPackage = values?.isPackage ?? false
        if isDirectory && !isPackage {
            let children = ((try? fileManager.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
                options: [.skipsHiddenFiles]
            )) ?? [])
                .filter { $0.lastPathComponent != backupFolderName }
                .map { readNode(url: $0, fileManager: fileManager) }
            return PreviewNode(name: url.lastPathComponent, isDirectory: true, children: children, renamedFrom: nil)
        }
        return PreviewNode(name: url.lastPathComponent, isDirectory: isDirectory, children: nil, renamedFrom: nil)
    }

    private static func planNode(
        _ node: inout PreviewNode,
        request: CleanupRequest,
        isRoot: Bool,
        fileManager: FileManager,
        rootURL: URL
    ) {
        let extensions = Set(request.deleteExtensions.map { $0.lowercased() })
        if var children = node.children {
            for index in children.indices {
                planNode(&children[index], request: request, isRoot: false, fileManager: fileManager, rootURL: rootURL)
                if !children[index].isDirectory && request.deleteFiles {
                    let ext = (children[index].name as NSString).pathExtension.lowercased()
                    if extensions.contains(ext) {
                        children[index].trashed = true
                    }
                }
            }
            if request.deleteEmptyFolders && !isRoot && node.isDirectory {
                let kept = children.contains { !$0.trashed }
                if !kept {
                    node.trashed = true
                }
            }
            var claimed = Set<String>()
            for index in children.indices where !children[index].trashed {
                let child = children[index]
                let shouldRename = child.isDirectory ? request.renameFolders : request.renameFiles
                let desired = shouldRename
                    ? RenamingManager.formatName(
                        child.name,
                        separator: child.isDirectory ? request.folderSeparator : request.fileSeparator,
                        capitalization: child.isDirectory ? request.folderCapitalization : request.fileCapitalization,
                        preservingExtension: !child.isDirectory,
                        replacingSymbols: child.isDirectory && request.replaceFolderSymbols
                    )
                    : child.name
                let caseOnly = child.name != desired && child.name.compare(desired, options: .caseInsensitive) == .orderedSame
                if desired != child.name && (caseOnly || !claimed.contains(desired.lowercased())) {
                    children[index].renamedFrom = child.name
                    children[index].name = desired
                }
                claimed.insert(children[index].name.lowercased())
            }
            children.sort { lhs, rhs in
                if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory && !rhs.isDirectory }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
            node.children = children
        }
        if isRoot && request.renameFolders && !node.trashed {
            let newName = RenamingManager.formatName(
                node.name,
                separator: request.folderSeparator,
                capitalization: request.folderCapitalization,
                preservingExtension: false,
                replacingSymbols: request.replaceFolderSymbols
            )
            if newName != node.name {
                let destination = rootURL.deletingLastPathComponent().appendingPathComponent(newName)
                let caseOnly = node.name.compare(newName, options: .caseInsensitive) == .orderedSame
                if caseOnly || !fileManager.fileExists(atPath: destination.path) {
                    node.renamedFrom = node.name
                    node.name = newName
                }
            }
        }
    }

    private static func countChanges(_ node: PreviewNode) -> (renames: Int, files: Int, folders: Int) {
        var renames = node.renamedFrom == nil ? 0 : 1
        var files = (!node.isDirectory && node.trashed) ? 1 : 0
        var folders = (node.isDirectory && node.trashed) ? 1 : 0
        for child in node.children ?? [] {
            let nested = countChanges(child)
            renames += nested.renames
            files += nested.files
            folders += nested.folders
        }
        return (renames, files, folders)
    }

    private static func renameLines(_ node: PreviewNode, depth: Int) -> [PreviewLine] {
        if node.trashed { return [] }
        let childLines = (node.children ?? []).flatMap { renameLines($0, depth: depth + 1) }
        let renamed = node.renamedFrom != nil
        guard renamed || !childLines.isEmpty else { return [] }
        var lines: [PreviewLine] = []
        if depth >= 0 {
            lines.append(PreviewLine(depth: depth, name: node.name, previousName: node.renamedFrom, isDirectory: node.isDirectory))
        }
        lines.append(contentsOf: childLines)
        return lines
    }

    private static func trashLines(_ node: PreviewNode, depth: Int) -> [PreviewLine] {
        if !node.isDirectory {
            return node.trashed
                ? [PreviewLine(depth: max(depth, 0), name: node.name, previousName: nil, isDirectory: false)]
                : []
        }
        let childLines = (node.children ?? []).flatMap { trashLines($0, depth: depth + 1) }
        guard node.trashed || !childLines.isEmpty else { return [] }
        var lines: [PreviewLine] = []
        if depth >= 0 {
            lines.append(PreviewLine(depth: depth, name: node.name, previousName: nil, isDirectory: true, removesFolder: node.trashed))
        }
        lines.append(contentsOf: childLines)
        return lines
    }

    private static func removeEmptyFolders(under root: URL, fileManager: FileManager, lines: inout [String]) {
        var removedSomething = true
        var passes = 0
        while removedSomething && passes < 30 {
            passes += 1
            removedSomething = false
            guard let enumerator = fileManager.enumerator(
                at: root,
                includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { return }
            var directories: [URL] = []
            while let url = enumerator.nextObject() as? URL {
                if url.lastPathComponent == backupFolderName {
                    enumerator.skipDescendants()
                    continue
                }
                let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
                if values?.isDirectory == true && values?.isPackage != true {
                    directories.append(url)
                }
            }
            directories.sort { $0.pathComponents.count > $1.pathComponents.count }
            for directory in directories {
                let contents = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
                if contents.contains(where: { $0.lastPathComponent != backupFolderName }) { continue }
                do {
                    try fileManager.trashItem(at: directory, resultingItemURL: nil)
                    lines.append(stamp("Moved empty folder \(directory.lastPathComponent) to the Trash."))
                    removedSomething = true
                } catch {
                    lines.append(stamp("Could not trash \(directory.lastPathComponent): \(error.localizedDescription)"))
                }
            }
        }
    }

    private static func isCaseOnlyChange(from source: URL, to destination: URL) -> Bool {
        source.deletingLastPathComponent().path == destination.deletingLastPathComponent().path
            && source.lastPathComponent.compare(destination.lastPathComponent, options: .caseInsensitive) == .orderedSame
            && source.lastPathComponent != destination.lastPathComponent
    }

    private static func moveItem(from source: URL, to destination: URL, fileManager: FileManager) throws {
        if isCaseOnlyChange(from: source, to: destination) {
            let temporary = source.deletingLastPathComponent().appendingPathComponent(".vanilla-\(UUID().uuidString)")
            try fileManager.moveItem(at: source, to: temporary)
            try fileManager.moveItem(at: temporary, to: destination)
        } else {
            try fileManager.moveItem(at: source, to: destination)
        }
    }

    private static func copyIntoBackup(_ file: URL, root: URL) throws {
        let fileManager = FileManager.default
        let rootPath = root.standardizedFileURL.path
        let filePath = file.standardizedFileURL.path
        let relative: String
        if filePath.hasPrefix(rootPath + "/") {
            relative = String(filePath.dropFirst(rootPath.count + 1))
        } else {
            relative = file.lastPathComponent
        }
        let destination = root
            .appendingPathComponent(backupFolderName, isDirectory: true)
            .appendingPathComponent(relative)
        try fileManager.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: file, to: destination)
    }

    private static func stamp(_ message: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM/dd/yy HH:mm:ss"
        return "\(formatter.string(from: Date())) - \(message)"
    }
}
