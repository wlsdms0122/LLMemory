//
//  DanglingNoteRefRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct DanglingNoteRefRule: NoteLintRule {
    // MARK: - Property
    let code = "dangling-note-ref"
    let severity = LintSeverity.warn
    
    private static let tokenRegex = try! NSRegularExpression(
        pattern: #"`([a-z][a-z0-9-]*(?:\.[a-z0-9][a-z0-9-]*)*)`"#
    )
    private static let wikilinkRegex = try! NSRegularExpression(
        pattern: #"\[\[([a-z][a-z0-9-]*(?:\.[a-z0-9][a-z0-9-]*)*)\]\]"#
    )
    
    private let distance = EditDistance()
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ note: NoteLintInput, _ index: LintCorpusIndex) -> [LintFinding] {
        var seen = Set<String>()
        var findings: [LintFinding] = []
        
        for lineIndex in note.document.contentLineIndices() {
            let line = note.document.lines[lineIndex]
            let nsLine = line as NSString
            let range = NSRange(location: 0, length: nsLine.length)
            
            for regex in [Self.tokenRegex, Self.wikilinkRegex] {
                regex.enumerateMatches(in: line, range: range) { match, _, _ in
                    guard let match else { return }
                    
                    let token = nsLine.substring(with: match.range(at: 1))
                    
                    guard token.contains("-") || token.contains("."),
                        token.utf8.count > 3,
                        !isSelf(token, note.nid),
                        !index.ids.contains(token),
                        seen.insert(token).inserted
                    else {
                        return
                    }
                    
                    guard let nearest = nearestId(
                        token,
                        index.ids,
                        excluding: note.nid
                    ) else {
                        return
                    }
                    
                    findings.append(
                        .init(
                            "body reference `\(token)` is not a note id (body line \(lineIndex + 1)) — nearest id: \(nearest)",
                            key: "tok:\(token)"
                        )
                    )
                }
            }
        }
        
        return findings
    }
    
    /// The note a citation that is no id most likely means: one of the same name elsewhere, else one an edit away, else
    /// the only one it is the start or the end of. A citation without a branch is held against names alone.
    func nearestId(
        _ token: String,
        _ ids: Set<String>,
        excluding nid: String
    ) -> String? {
        let isAddress = token.contains(".")
        let name = lastLabel(of: token)
        let branch = token.prefix { character in character != "." } + "."
        let mayBeMisplaced = !isAddress || ids.contains { id in id.hasPrefix(branch) }
        var sameName: [String] = []
        var edit1: [String] = []
        var extensions: [String] = []
        
        for id in ids where id != nid {
            let candidate = isAddress ? id[...] : lastLabel(of: id)
            
            if mayBeMisplaced, lastLabel(of: id) == name {
                sameName.append(id)
            } else if abs(candidate.utf8.count - token.utf8.count) <= 1,
                distance.withinOne(String(candidate), token) {
                edit1.append(id)
            } else if candidate.hasPrefix(token + "-") || candidate.hasSuffix("-" + token) {
                extensions.append(id)
            }
        }
        
        if let near = sameName.min() ?? edit1.min() { return near }
        
        return extensions.count == 1 ? extensions[0] : nil
    }
    
    // MARK: - Private
    private func isSelf(_ token: String, _ nid: String) -> Bool {
        token == nid || token[...] == lastLabel(of: nid)
    }
    
    private func lastLabel(of id: String) -> Substring {
        guard let dot = id.utf8.lastIndex(of: UInt8(ascii: ".")) else { return id[...] }
        
        return id[id.utf8.index(after: dot)...]
    }
}
