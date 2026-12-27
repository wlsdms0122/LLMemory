//
//  CLIRunner.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation

struct CLIRunner {
    // MARK: - Property
    /// SwiftPM names the built artifact after the executable product, so this literal is the one place
    /// the harness can drift out of sync with Package.swift — CLIBinaryWiringTests pins it.
    static let product = "llmemory"
    
    let candidates: [URL]
    
    var binary: URL? {
        candidates.first { url in FileManager.default.fileExists(atPath: url.path) }
    }
    
    // MARK: - Initializer
    init(source: PackageSource = PackageSource()) {
        candidates = ["debug", "release"].map { configuration in
            source.root.appendingPathComponent(".build/\(configuration)/\(Self.product)")
        }
    }
    
    // MARK: - Public
    /// Given a sandbox, the command may write nowhere else, and is told that its temporary files go there.
    @discardableResult
    func run(_ arguments: [String], standardInput: String? = nil, sandbox: URL? = nil) -> CLIResult {
        guard let binary else {
            return CLIResult(exitCode: -1, standardOutput: "", standardError: """
                harness: CLI binary not found — the integration suite drives the real executable, so \
                this is a broken harness, not a product failure. Searched:
                \(candidates.map(\.path).joined(separator: "\n"))
                """)
        }
        
        let process = Process()
        
        process.executableURL = binary
        process.arguments = arguments
        process.environment = isolatedEnvironment()
        
        if let sandbox, let path = realpath(sandbox.path, nil).map({ path in String(cString: path) }) {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
            process.arguments = ["-p", """
                (version 1)(allow default)(deny file-write*)
                (allow file-write* (subpath "\(path)") (literal "/dev/null"))
                """, binary.path] + arguments
            process.environment?["TMPDIR"] = path
        }
        
        let outputPipe = Pipe()
        let errorPipe = Pipe()
        
        process.standardOutput = outputPipe
        process.standardError = errorPipe
        
        if let standardInput {
            let inputPipe = Pipe()
            
            process.standardInput = inputPipe
            
            inputPipe.fileHandleForWriting.write(Data(standardInput.utf8))
            inputPipe.fileHandleForWriting.closeFile()
        }
        
        do {
            try process.run()
        } catch {
            return CLIResult(exitCode: -1, standardOutput: "", standardError: "spawn failed: \(error)")
        }
        
        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
        
        process.waitUntilExit()
        
        return CLIResult(
            exitCode: process.terminationStatus,
            standardOutput: String(data: outputData, encoding: .utf8) ?? "",
            standardError: String(data: errorData, encoding: .utf8) ?? ""
        )
    }
    
    // MARK: - Private
    /// The shell that runs the tests may itself be in a session.
    private func isolatedEnvironment() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        environment.removeValue(forKey: "MEMORY_SESSION_ID")
        
        return environment
    }
}
