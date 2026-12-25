//
//  FileSnapshot.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// What was at a place before a request wrote there, to be put back as it was.
struct FileSnapshot {
    enum Content: Codable, Equatable {
        case absent
        case link(destination: String)
        case file(contents: Data, permissions: Int?, modifiedAt: Date?)
    }
    
    // MARK: - Property
    let file: URL
    let content: Content
    
    /// What the file held, or nil when there was none.
    var text: String? {
        switch content {
        case .absent: nil
        case .link: (try? Data(contentsOf: file)).map { data in String(decoding: data, as: UTF8.self) }
        case let .file(contents, _, _): String(decoding: contents, as: UTF8.self)
        }
    }
    
    // MARK: - Initializer
    init(file: URL, content: Content) {
        self.file = file
        self.content = content
    }
    
    init(of file: URL) throws {
        let fileManager = FileManager.default
        self.file = file
        
        guard try NoteFile().isPresent(at: file) else {
            content = .absent
            return
        }
        
        let attributes = try fileManager.attributesOfItem(atPath: file.path)
        
        if attributes[.type] as? FileAttributeType == .typeSymbolicLink {
            content = .link(destination: try fileManager.destinationOfSymbolicLink(atPath: file.path))
        } else {
            content = .file(
                contents: try NoteFile().contents(of: file),
                permissions: attributes[.posixPermissions] as? Int,
                modifiedAt: attributes[.modificationDate] as? Date
            )
        }
    }
    
    // MARK: - Public
    func restore() throws {
        let fileManager = FileManager.default
        
        // A folder that refused what the request wrote refuses this too, so what is still there is left alone.
        if let current = try? FileSnapshot(of: file), current.content == content { return }
        
        switch content {
        case .absent:
            try removeIfPresent()
        
        case let .link(destination):
            try removeIfPresent()
            try fileManager.createSymbolicLink(atPath: file.path, withDestinationPath: destination)
        
        case let .file(contents, permissions, modifiedAt):
            var attributes: [FileAttributeKey: Any] = [:]
            attributes[.posixPermissions] = permissions
            attributes[.modificationDate] = modifiedAt
            
            // The write replaces a file in one step, and one removed before it would be lost when the write is refused.
            // It would follow a link.
            if (try? fileManager.destinationOfSymbolicLink(atPath: file.path)) != nil { try removeIfPresent() }
            
            try contents.write(to: file, options: .atomic)
            try fileManager.setAttributes(attributes, ofItemAtPath: file.path)
        }
    }
    
    // MARK: - Private
    private func removeIfPresent() throws {
        if try NoteFile().isPresent(at: file) { try FileManager.default.removeItem(at: file) }
    }
}
