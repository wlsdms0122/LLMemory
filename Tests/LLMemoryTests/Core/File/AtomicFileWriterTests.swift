//
//  AtomicFileWriterTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/27/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Atomic File Writer Tests")
final class AtomicFileWriterTests {
    // MARK: - Property
    private let folder: URL
    private let temporaryFile: URL
    private let file: URL
    private let sut: AtomicFileWriter
    
    // MARK: - Initializer
    init() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("llmemory-test-\(UUID().uuidString)")
        
        folder = root.appendingPathComponent("folder")
        temporaryFile = root.appendingPathComponent("write.tmp")
        file = folder.appendingPathComponent("letter")
        sut = AtomicFileWriter(temporaryFile: temporaryFile)
        
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    
    // MARK: - Test
    @Test("a file that is written again keeps its permissions, and nothing else is left")
    func replacedFileKeepsPermissions() throws {
        // Given
        try sut.write("before", to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o440], ofItemAtPath: file.path)
        
        // When
        try sut.write("after", to: file)
        
        // Then
        #expect(try String(contentsOf: file, encoding: .utf8) == "after")
        #expect(try permissions(of: file) == 0o440)
        #expect(!FileManager.default.fileExists(atPath: temporaryFile.path))
    }
    
    @Test("what a write that was cut short left gives nothing to the next one, not even its permissions")
    func leftoverIsNotTakenOver() throws {
        // Given
        try "a longer text that was cut short".write(to: temporaryFile, atomically: false, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o400], ofItemAtPath: temporaryFile.path)
        
        // When
        try sut.write("text", to: file)
        
        // Then
        #expect(try String(contentsOf: file, encoding: .utf8) == "text")
        #expect(try permissions(of: file) != 0o400)
    }
    
    @Test("a write that is refused leaves the file as it was, and nothing beside it")
    func refusedWriteLeavesNothing() throws {
        // Given
        try sut.write("before", to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        
        // When
        #expect(throws: AtomicFileWriterError.self) { try sut.write("after", to: file) }
        
        // Then
        #expect(try String(contentsOf: file, encoding: .utf8) == "before")
        #expect(!FileManager.default.fileExists(atPath: temporaryFile.path))
    }
    
    // MARK: - Public
    // MARK: - Private
    private func permissions(of file: URL) throws -> Int? {
        try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int
    }
    
    deinit {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
        try? FileManager.default.removeItem(at: folder.deletingLastPathComponent())
    }
}
