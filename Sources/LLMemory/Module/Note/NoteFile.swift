//
//  NoteFile.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import CryptoKit
import Foundation

/// File-level note mechanics — parsing, hashing, path mapping. Row and FTS
/// projections are note operations.
struct NoteFile: Sendable {
    // MARK: - Property
    // Markers carry dots now that an id does. Widening only adds marker rows —
    // an edge still needs an exact match against a real id, so a config key
    // like `links.read_gain` reaching the table costs nothing and links nothing.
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
    
    /// A hash of what a file says, the same for each layout it can be said in: that of the file an operation would write.
    func saidHash(of reading: NoteReading) throws -> String {
        contentHash(Data((try frontmatter.dump(reading.document) + reading.body).utf8))
    }
    
    /// When the file was last written. A link has a time of its own, which is not that of what it leads to.
    func writtenAt(_ url: URL) throws -> Int {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.resolvingSymlinksInPath().path)
            
            return Int((attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)
        } catch {
            throw NoteUnreadable(path: url.path, reason: error.localizedDescription)
        }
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
    
    /// The text with each citation of one note made a citation of another.
    func rewritingCitations(in body: String, from: String, to: String) -> String {
        guard citations(in: body).contains(from) else { return body }
        
        let linked = body.replacingOccurrences(of: "[[\(from)]]", with: "[[\(to)]]", options: .literal)
        
        guard citations(in: "`\(from)`").contains(from) else { return linked }
        
        // An id too short to be cited in backticks is cited in brackets.
        let citation = citations(in: "`\(to)`").contains(to) ? "`\(to)`" : "[[\(to)]]"
        
        return linked.replacingOccurrences(of: "`\(from)`", with: citation, options: .literal)
    }
    
    func requireNote(at url: URL) throws -> NoteReading {
        guard let reading = try readNoteIfPresent(at: url) else {
            throw NoteUnreadable(path: url.path, reason: "file does not exist")
        }
        
        return reading
    }
    
    /// What a file says, for one who will write it again. It throws a line that writing would lose.
    func parse(at url: URL) throws -> (FrontmatterDocument, String) {
        let reading = try requireNote(at: url)
        
        if let fault = reading.faults.first { throw fault }
        
        return (reading.document, reading.body)
    }
    
    /// What the file says, or nil when there is none. It throws only when the file cannot be looked at.
    func readNoteIfPresent(at url: URL) throws -> NoteReading? {
        guard try isPresent(at: url) else { return nil }
        
        return frontmatter.read(try contents(of: url))
    }
    
    /// Whether something is at the place. `fileExists` says no as well where it may not look.
    func isPresent(at url: URL) throws -> Bool {
        do {
            _ = try FileManager.default.attributesOfItem(atPath: url.path)
            
            return true
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return false
        } catch {
            throw NoteUnreadable(path: url.path, reason: error.localizedDescription)
        }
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
