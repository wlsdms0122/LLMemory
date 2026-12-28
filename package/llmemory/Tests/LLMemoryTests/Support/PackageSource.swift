//
//  PackageSource.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation

/// The folder of the Swift package and the repository it is kept in.
struct PackageSource {
    // MARK: - Property
    let root: URL
    
    var manifest: URL { root.appendingPathComponent("Package.swift") }
    
    private let repository: URL
    
    // MARK: - Initializer
    init() {
        root = Self.folder(holding: "Package.swift")
        repository = Self.folder(holding: "manifest.toml")
    }
    
    // MARK: - Public
    /// A file of the repository.
    func file(_ relativePath: String) -> URL {
        repository.appendingPathComponent(relativePath)
    }
    
    // MARK: - Private
    /// The nearest folder above this file that holds one of the name.
    private static func folder(holding name: String) -> URL {
        var directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        
        while directory.path != "/" {
            if FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path) { break }
            
            directory = directory.deletingLastPathComponent()
        }
        
        return directory
    }
}
