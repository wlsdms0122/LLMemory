//
//  NoteOversizedRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct NoteOversizedRule: NoteLintRule {
    // MARK: - Property
    let code = "note-oversized"
    let severity = LintSeverity.warn
    
    private let sectionEdit = SectionEdit()
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ note: NoteLintInput, _ index: LintCorpusIndex) -> [LintFinding] {
        guard note.frontmatter.template == nil, !note.frontmatter.locked else { return [] }
        
        let threshold = index.oversizedWords
        let words = sectionEdit.wordCount(note.body)
        
        guard words >= threshold,
            let given = index.wordsPerOpening[note.nid], (given * 1e9).rounded() / 1e9 >= Double(threshold)
        else {
            return []
        }
        
        let sections = sectionEdit.sectionCount(note.body)
        
        return [
            .init(
                "\(words) words in \(sections) sections, and an opening gives back \(Int(given.rounded())) on average; "
                    + "inspect shape with `query get \(note.nid) --toc`, read parts with --section"
            )
        ]
    }
    
    // MARK: - Private
}
