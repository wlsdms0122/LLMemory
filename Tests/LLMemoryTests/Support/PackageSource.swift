//
//  PackageSource.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation

struct PackageSource {
    // MARK: - Property
    let root: URL
    
    var manifest: URL { root.appendingPathComponent("Package.swift") }
    
    // MARK: - Initializer
    init() {
        var directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        let fileManager = FileManager.default
        
        while directory.path != "/" {
            if fileManager.fileExists(atPath: directory.appendingPathComponent("Package.swift").path) { break }
            
            directory = directory.deletingLastPathComponent()
        }
        
        root = directory
    }
    
    // MARK: - Public
    func file(_ relativePath: String) -> URL {
        root.appendingPathComponent(relativePath)
    }
    
    // MARK: - Private
}
