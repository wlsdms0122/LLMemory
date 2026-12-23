//
//  NoteFile.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation
import CryptoKit

// File-level note mechanics — parsing, hashing, path mapping. Row and FTS
// projections are note operations.
struct NoteFile: Sendable {
    // MARK: - Property
    // Markers carry dots now that an id does. Widening only adds marker rows —
    // an edge still needs an exact match against a real id, so a config key
    // like `priming.alpha` reaching the table costs nothing and links nothing.
    private static let wikilinkRegex = try! NSRegularExpression(
        pattern: #"\[\[([a-z0-9][a-z0-9-]*(?:\.[a-z0-9][a-z0-9-]*)*)\]\]"#
    )
    private static let backtickIdRegex = try! NSRegularExpression(
        pattern: #"`([a-z][a-z0-9-]{2,}(?:\.[a-z0-9][a-z0-9-]*)*)`"#
    )
    
    private let frontmatter = Frontmatter()

    // MARK: - Initializer
    // MARK: - Public
    func contentHash(_ data: Data) -> String {
        let digest = SHA256.hash(data: data)
        
        return String(digest.map { byte in String(format: "%02x", byte) }.joined().prefix(16))
    }
    
    /// Every id the body cites, in either citation form.
    func citations(in body: String) -> Set<String> {
        let text = body as NSString
        let range = NSRange(location: 0, length: text.length)
        
        return Set(
            [Self.backtickIdRegex, Self.wikilinkRegex]
                .flatMap { regex in regex.matches(in: body, range: range) }
                .map { match in text.substring(with: match.range(at: 1)) }
        )
    }
    
    func requireNote(at url: URL) throws -> NoteReading {
        guard let reading = try readNoteIfPresent(at: url) else {
            throw NoteUnreadable(path: url.path, reason: "file does not exist")
        }
        
        return reading
    }
    
    /// What the file says, or nil when there is none. It throws only when the file cannot be looked at.
    func readNoteIfPresent(at url: URL) throws -> NoteReading? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        
        return frontmatter.read(try contents(of: url))
    }
    
    func contents(of url: URL) throws -> Data {
        do {
            return try Data(contentsOf: url)
        } catch {
            throw NoteUnreadable(path: url.path, reason: error.localizedDescription)
        }
    }
    
    // MARK: - Private
}
