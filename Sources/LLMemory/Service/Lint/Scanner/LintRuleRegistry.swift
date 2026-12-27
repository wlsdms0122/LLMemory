//
//  LintRuleRegistry.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

/// The rule catalog, grouped by what a rule needs to see: a parsed document, a note, a note plus the DB, or the corpus
/// plus the DB. `allRules`, `dismissibleCodes` and `errorCodes` are derived from these four lists.
struct LintRuleRegistry: Sendable {
    // MARK: - Property
    let documentRules: [any LintDocumentRule]
    
    let noteRules: [any NoteLintRule]
    
    let noteDBRules: [any NoteDBLintRule]
    
    let corpusDBRules: [any CorpusDBLintRule]
    
    var allRules: [(code: String, severity: LintSeverity)] {
        documentRules.map { rule in (rule.code, rule.severity) }
            + noteRules.map { rule in (rule.code, rule.severity) }
            + noteDBRules.map { rule in (rule.code, rule.severity) }
            + corpusDBRules.map { rule in (rule.code, rule.severity) }
    }
    
    var dismissibleCodes: Set<String> {
        Set(allRules.filter { rule in rule.severity == .warn }.map { rule in rule.code })
    }
    
    var errorCodes: Set<String> {
        Set(allRules.filter { rule in rule.severity == .error }.map { rule in rule.code })
    }
    
    private let sectionEdit = SectionEdit()
    
    // MARK: - Initializer
    /// The defaults are the shipped catalog. To run a different one, pass it here so the registry knows its codes. A
    /// finding from a rule outside the registry has an unknown code, and nobody can answer it.
    init(
        documentRules: [any LintDocumentRule] = [
            FenceUnclosedRule(),
            BareHashLineRule(),
            WikilinkStyleRule(),
            HeadingSkipRule(),
            AdjacentEmptyHeadingRule(),
            EmptySectionRule()
        ],
        noteRules: [any NoteLintRule] = [
            NoTagsRule(),
            EmptySummaryRule(),
            SummaryLongRule(),
            EmptyTitleRule(),
            FieldTypoRule(),
            StaleSourceRule(),
            EmptyBodyRule(),
            TinyBodyRule(),
            PathCollisionRule(),
            DanglingNoteReferenceRule(),
            TagAliasViolationRule(),
            NoteOversizedRule(),
            GrowthUnboundedRule()
        ],
        noteDBRules: [any NoteDBLintRule] = [
            EnrichThinRule(),
            TemplateDriftRule()
        ],
        corpusDBRules: [any CorpusDBLintRule] = [
            IsolatedNoteRule(),
            FragmentUnlinkedRule(),
            GistMissingRule(),
            SingleTagRule(),
            TagNearDuplicateRule()
        ]
    ) {
        self.documentRules = documentRules
        self.noteRules = noteRules
        self.noteDBRules = noteDBRules
        self.corpusDBRules = corpusDBRules
    }
    
    // MARK: - Public
    func document(nid: String, body: String) -> LintDocument {
        let lines = body.textLines()
        let fences = sectionEdit.scanFences(lines)
        var ancestors: [(level: Int, marker: String)] = []
        let sections = sectionEdit.splitSections(body).map { section -> LintSection in
            while let last = ancestors.last, last.level >= section.level {
                ancestors.removeLast()
            }
            
            let marker = "\(String(repeating: "#", count: section.level)) \(section.title)"
            let path = (ancestors.map(\.marker) + [marker]).joined(separator: " > ")
            ancestors.append((section.level, marker))
            
            return .init(
                level: section.level,
                title: section.title,
                lineStart: section.lineStart,
                lineEnd: section.lineEnd,
                path: path
            )
        }
        
        return LintDocument(
            id: nid,
            lines: lines,
            sections: sections,
            inFence: fences.mask,
            unclosedFence: fences.unclosedOpen
        )
    }
    
    // MARK: - Private
}
