//
//  FileManager+AccessControl.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

import Foundation

extension FileManager {
    // MARK: - Public
    /// Does something while no file can be made in a folder, though those there can be removed. Permissions cannot tell
    /// the two apart, and an access control list can.
    func refusingNewFiles<Value>(in folder: URL, _ body: () async throws -> Value) async throws -> Value {
        try changeAccess(of: folder, "+a", "everyone deny add_file")
        defer { try? changeAccess(of: folder, "-N") }
        
        return try await body()
    }
    
    // MARK: - Private
    private func changeAccess(of folder: URL, _ arguments: String...) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/chmod")
        process.arguments = arguments + [folder.path]
        
        try process.run()
        process.waitUntilExit()
        
        guard process.terminationStatus == 0 else { throw TestFailure("chmod exited with \(process.terminationStatus)") }
    }
}
