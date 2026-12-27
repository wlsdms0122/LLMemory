//
//  BrainLayout.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// Where one brain keeps its files, such as the database, the notes and the trash. Every location is derived from
/// `brainRoot`.
struct BrainLayout: Sendable {
    // MARK: - Property
    let brainRoot: URL
    
    var dataDirectory: URL { brainRoot.appendingPathComponent("data") }
    var db: URL { dataDirectory.appendingPathComponent("memory.db") }
    
    /// For the files of the notes. Whoever writes holds the write lock.
    var writer: AtomicFileWriter {
        AtomicFileWriter(temporaryFile: dataDirectory.appendingPathComponent("note.tmp"))
    }
    
    var journal: RequestJournal {
        RequestJournal(
            file: dataDirectory.appendingPathComponent("request.journal"),
            root: brainRoot,
            writer: writer
        )
    }
    
    var cortexRoot: URL { brainRoot.appendingPathComponent("cortex") }
    var notes: URL { cortexRoot }
    var trash: URL { cortexRoot.appendingPathComponent(".trash") }
    
    // MARK: - Initializer
    /// A home is taken as written and resolved once, so two spellings of the
    /// same directory cannot become two brains.
    init(home: String) {
        let expanded = URL(fileURLWithPath: (home as NSString).expandingTildeInPath)
        
        brainRoot = expanded.resolvingSymlinksInPath().standardized
    }
    
    // MARK: - Public
    func relative(of file: URL) -> String? {
        let abs = canonical(file)
        let root = canonical(brainRoot)
        let prefix = root.hasSuffix("/") ? root : root + "/"
        
        guard abs.hasPrefix(prefix) else { return nil }
        
        return String(abs.dropFirst(prefix.count))
    }
    
    func requireRelative(of file: URL) throws -> String {
        guard let relativePath = relative(of: file) else {
            throw BrainLayoutError.notUnderBrainRoot(file.path)
        }
        
        return relativePath
    }
    
    func liveNoteRejection(of file: URL) -> String? {
        guard let relative = relative(of: file) else {
            return "outside brain home \(brainRoot.path)"
        }
        
        let components = relative.split(separator: "/").map(String.init)
        
        guard components.first == "cortex" else { return "not under cortex/" }
        
        guard file.pathExtension == "md" else { return "not a .md note file" }
        
        // No file name under `cortex/` is reserved, and a name that cannot be an id is not refused here. It is left for
        // the id check to report, because a note file skipped silently is knowledge the brain does not have.
        if components.count > 1, components[1] == ".trash" {
            return "under cortex/.trash: a trashed note comes back through the restore op, not by reindexing in place"
        }
        
        if components.count > 1, components[1] == ".archive" {
            return "under cortex/.archive"
        }
        
        return nil
    }
    
    /// Every Markdown file of the cortex outside its trash and archive, in the order of paths. It throws when a folder
    /// cannot be looked into: what is in it is not known to be gone.
    ///
    /// Each comes with its path from the brain's home as the folders name it. A URL would give another form of a name
    /// that is not ASCII.
    func scanNotes() throws -> [(file: URL, relativePath: String)] {
        var files: [(file: URL, relativePath: String)] = []
        
        try collectNotes(in: cortexRoot, relativePath: "cortex", into: &files)
        
        return files.sorted { lhs, rhs in lhs.relativePath.utf8.lexicographicallyPrecedes(rhs.relativePath.utf8) }
    }
    
    /// Whether a reading of every file comes to this one: it enters no folder that is a link.
    func isBelowLink(_ file: URL) -> Bool {
        guard let relativePath = relative(of: file) else { return false }
        
        var folder = cortexRoot
        
        return relativePath.split(separator: "/").dropFirst().dropLast().contains { name in
            folder = folder.appendingPathComponent(String(name))
            
            let type = try? FileManager.default.attributesOfItem(atPath: folder.path)[.type] as? FileAttributeType
            
            return type == .typeSymbolicLink
        }
    }
    
    /// The id gives the location: `a.b.c` lives at `cortex/a/b/c.md`. `file(forId:)` and `id(ofFile:)` are inverses. The
    /// location is derived and not stored, so it cannot drift from the id.
    func file(forId id: String) -> URL {
        let labels = NoteAddress.labels(of: id)
        
        return labels.dropLast()
            .reduce(notes) { url, label in url.appendingPathComponent(label) }
            .appendingPathComponent("\((labels.last ?? id)).md")
    }
    
    /// The note's path relative to the brain home, as shown in output.
    func relativeFile(forId id: String) -> String {
        NoteAddress.relativeFile(forId: id)
    }
    
    /// The result must map back to the same file through `file(forId:)`. Without that check, `cortex/a/b.c.md` and
    /// `cortex/a/b/c.md` would both spell `a.b.c`, and one note could silently overwrite the other.
    func id(ofFile file: URL) -> String? {
        guard let relative = relative(of: file) else { return nil }
        
        let components = relative.split(separator: "/").map(String.init)
        
        guard components.first == "cortex", components.count > 1,
            let name = components.last, name.hasSuffix(".md")
        else {
            return nil
        }
        
        var labels = Array(components.dropFirst())
        labels[labels.count - 1] = String(name.dropLast(3))
        
        let id = labels.joined(separator: ".")
        
        guard NoteAddress.isID(id), canonical(self.file(forId: id)) == canonical(file) else { return nil }
        
        return id
    }
    
    /// Why a file cannot be addressed, for the surfaces that must not skip it quietly.
    func addressRejection(of file: URL) -> String? {
        guard id(ofFile: file) == nil else { return nil }
        
        return "no note's place: each part of the path must be a-z, 0-9 and '-', starting with a letter or a digit"
    }
    
    func canonicalPath(_ url: URL) -> String { canonical(url) }
    
    // MARK: - Private
    private func collectNotes(
        in folder: URL,
        relativePath: String,
        into files: inout [(file: URL, relativePath: String)]
    ) throws {
        let fileManager = FileManager.default
        
        do {
            for name in try fileManager.contentsOfDirectory(atPath: folder.path) {
                let url = folder.appendingPathComponent(name)
                let type: FileAttributeType?
                
                do {
                    type = try fileManager.attributesOfItem(atPath: url.path)[.type] as? FileAttributeType
                } catch let error as CocoaError where error.code == .fileReadNoSuchFile && id(ofFile: url) == nil {
                    // Gone since the folder was listed, as what an editor writes to before it takes the note's place.
                    continue
                }
                
                var leadsToFolder: ObjCBool = false
                
                if type == .typeDirectory {
                    guard folder != cortexRoot || ![".trash", ".archive"].contains(name) else { continue }
                    
                    try collectNotes(in: url, relativePath: "\(relativePath)/\(name)", into: &files)
                } else if name.hasSuffix(".md"), type == .typeRegular || type == .typeSymbolicLink,
                    !(fileManager.fileExists(atPath: url.path, isDirectory: &leadsToFolder) && leadsToFolder.boolValue) {
                    files.append((url, "\(relativePath)/\(name)"))
                }
            }
        } catch let error as BrainLayoutError {
            throw error
        } catch {
            throw BrainLayoutError.unreadableFolder(path: relativePath, reason: error.localizedDescription)
        }
    }
    
    private func canonical(_ url: URL) -> String {
        let path = url.standardized.path
        for aliased in ["/tmp", "/var", "/etc"] {
            let privatized = "/private" + aliased
            
            if path == privatized {
                return aliased
            }
            
            if path.hasPrefix(privatized + "/") {
                return aliased + String(path.dropFirst(privatized.count))
            }
        }
        
        return path
    }
}
