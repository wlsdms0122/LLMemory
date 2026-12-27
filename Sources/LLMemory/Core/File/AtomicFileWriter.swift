//
//  AtomicFileWriter.swift
//  LLMemory
//
//  Created by JSilver on 12/27/26.
//

import Foundation

/// Writes a file in one step: whoever reads it finds what was there or what was written, and never a part of it.
///
/// The contents are written to a temporary file and moved from there. It is one file for every write, so a process that
/// ends in between leaves no more than that one, and the next write removes it. Only one write may run at a time.
struct AtomicFileWriter: Sendable {
    // MARK: - Property
    private let temporaryFile: URL
    
    // MARK: - Initializer
    init(temporaryFile: URL) {
        self.temporaryFile = temporaryFile
    }
    
    // MARK: - Public
    func write(_ text: String, to file: URL) throws {
        try write(Data(text.utf8), to: file)
    }
    
    /// What was there gives its permissions to what is written. A link is replaced, and what it leads to stays.
    func write(_ contents: Data, to file: URL) throws {
        try removeTemporaryFile()
        
        do {
            try contents.write(to: temporaryFile)
            
            if let permissions = permissions(of: file) {
                try FileManager.default.setAttributes(
                    [.posixPermissions: permissions],
                    ofItemAtPath: temporaryFile.path
                )
            }
            
            try move(contents, to: file)
        } catch {
            try? removeTemporaryFile()
            
            throw error
        }
    }
    
    /// Removes what a write that was cut short left.
    func removeTemporaryFile() throws {
        guard unlink(temporaryFile.path) != 0 else { return }
        
        let errorNumber = errno
        
        guard errorNumber != ENOENT else { return }
        
        throw AtomicFileWriterError.failed(path: temporaryFile.path, errno: errorNumber)
    }
    
    // MARK: - Private
    private func permissions(of file: URL) -> Int? {
        let attributes = try? FileManager.default.attributesOfItem(atPath: file.resolvingSymlinksInPath().path)
        
        return attributes?[.posixPermissions] as? Int
    }
    
    private func move(_ contents: Data, to file: URL) throws {
        guard rename(temporaryFile.path, file.path) != 0 else { return }
        
        let errorNumber = errno
        
        // Nothing is moved to another volume in one step, and the system finds a temporary place on that one.
        guard errorNumber == EXDEV else {
            throw AtomicFileWriterError.failed(path: file.path, errno: errorNumber)
        }
        
        try contents.write(to: file, options: .atomic)
        try removeTemporaryFile()
    }
}
