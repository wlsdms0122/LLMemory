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
                        index.names,
                        excluding: note.nid
                    )
                    else {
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
        _ names: NoteNameIndex,
        excluding nid: String
    ) -> String? {
        let isAddress = token.contains(".")
        let branch = token.prefix { character in character != "." } + "."
        let mayBeMisplaced = !isAddress || !names.addresses.ids(startingWith: String(branch)).isEmpty
        let sameName = mayBeMisplaced ? names.ids(named: NoteAddress.lastLabel(of: token)) : []
        
        if let near = sameName.filter({ id in id != nid }).min() { return near }
        
        let spellings = isAddress ? names.addresses : names.lastLabels
        
        if let near = spellings.ids(oneEditFrom: token).filter({ id in id != nid }).min() { return near }
        
        let extensions = Set(spellings.ids(startingWith: token + "-") + spellings.ids(endingWith: "-" + token))
            .subtracting([nid])
        
        return extensions.count == 1 ? extensions.first : nil
    }
    
    // MARK: - Private
    private func isSelf(_ token: String, _ nid: String) -> Bool {
        token == nid || token[...] == NoteAddress.lastLabel(of: nid)
    }
}
