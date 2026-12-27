//
//  BrainLayout.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// Where one brain keeps its files — the store's database, the note corpus, the
/// trash. It is the brain's, not the corpus's: a home is what makes these
/// locations answerable at all, and every one of them is derived from it.
///
/// Which is also what separates it from NoteAddress: the grammar of an id needs
/// no brain, and the location of the note it names needs nothing else.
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
    
    /// The same answer as relative(of:), for callers that cannot carry on
    /// without one — a file outside this brain is not a file it can name.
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
        
        // No file name under cortex/ is reserved — everything there is knowledge.
        // A name that cannot be an id is not skipped either: it is scanned and
        // then fails the id syntax loudly, because a knowledge file that the walk
        // silently steps over is a knowledge file the brain does not have.
        if components.count > 1, components[1] == ".trash" {
            return "under cortex/.trash — a trashed note comes back through the restore op, not by reindexing in place"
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
    
    // The address is the location. `a.b.c` lives at `cortex/a/b/c.md`, and
    // file(forId:)/id(ofFile:) are inverses — nothing about a note's
    // whereabouts is stored, so nothing about it can drift out of agreement
    // with itself.
    func file(forId id: String) -> URL {
        let labels = NoteAddress.labels(of: id)
        
        return labels.dropLast()
            .reduce(notes) { url, label in url.appendingPathComponent(label) }
            .appendingPathComponent("\((labels.last ?? id)).md")
    }
    
    /// The brain-relative spelling of the same address — what output surfaces
    /// show and what callers used to read off the removed column. It needs no
    /// home, so the grammar owns it and this only forwards.
    func relativeFile(forId id: String) -> String {
        NoteAddress.relativeFile(forId: id)
    }
    
    /// Strictly the inverse of file(forId:), verified rather than assumed. A dot
    /// inside a file name would otherwise make the pair many-to-one — cortex/a/b.c.md
    /// and cortex/a/b/c.md both spell a.b.c — and with the address as the only id,
    /// two files sharing one would mean one of them silently overwriting the other.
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
