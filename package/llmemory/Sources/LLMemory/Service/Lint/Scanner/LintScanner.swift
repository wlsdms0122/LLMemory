//
//  LintScanner.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Runs the lint rules, hides dismissed warnings and returns findings in a stable order.
struct LintScanner: LintScanning {
    // MARK: - Property
    let rules: LintRuleRegistry
    
    /// The brain being inspected. Its genes set the thresholds and its layout locates note files. It is passed in
    /// because the database transaction provides neither.
    let brain: BrainContext
    
    private let engine = LintEngine()
    
    var dismissibleCodes: Set<String> { rules.dismissibleCodes }
    
    var errorCodes: Set<String> { rules.errorCodes }
    
    private let noteFile = NoteFile()
    
    /// The thresholds this brain judges by. Read from the cache each time
    /// rather than held: a scanner outlives the scope it was built in, and a
    /// held value would score a later pass against a bar the brain has left.
    private var tuning: LintTuning { LintTuning(brain) }
    
    // MARK: - Initializer
    init(rules: LintRuleRegistry, brain: BrainContext) {
        self.rules = rules
        self.brain = brain
    }
    
    // MARK: - Public
    func ruleCatalog() -> [LintRuleInfo] {
        var catalog: [LintRuleInfo] = []
        
        catalog += rules.documentRules.map { rule in
            .init(code: rule.code, severity: rule.severity.rawValue, db: "document")
        }
        catalog += rules.noteRules.map { rule in
            .init(code: rule.code, severity: rule.severity.rawValue, db: "note")
        }
        catalog += rules.noteDBRules.map { rule in
            .init(code: rule.code, severity: rule.severity.rawValue, db: "note+db")
        }
        catalog += rules.corpusDBRules.map { rule in
            .init(code: rule.code, severity: rule.severity.rawValue, db: "corpus+db")
        }
        
        return catalog.sorted { lhs, rhs in (lhs.severity, lhs.code) < (rhs.severity, rhs.code) }
    }
    
    /// With an `id`, corpus rules do not run. Only `warn` findings can be suppressed by a dismissal. `limit` cuts the
    /// list after sorting, so errors are kept ahead of other findings.
    func scan(
        _ db: StoreTransaction,
        id: String?,
        code: String?,
        severity: String?,
        limit: Int?,
        includeDismissed: Bool
    ) throws -> [LintIssue] {
        let found = try id.map { id in try lintNote(db, nid: id) } ?? lintAll(db)
        var issues = try judged(db, found)
            .filter { judged in includeDismissed || judged.isOffered }
            .map(\.issue)
        
        if let code { issues = issues.filter { issue in issue.code == code } }
        
        if let severity { issues = issues.filter { issue in issue.severity == severity } }
        
        issues.sort { lhs, rhs in
            if lhs.severity != rhs.severity { return lhs.severity == "error" }
            
            if lhs.target != rhs.target {
                if lhs.target.db != rhs.target.db {
                    return lhs.target.db < rhs.target.db
                }
                
                return lhs.target.subject < rhs.target.subject
            }
            
            if lhs.code != rhs.code { return lhs.code < rhs.code }
            
            return lhs.message < rhs.message
        }
        
        if let limit, issues.count > limit { issues = Array(issues.prefix(limit)) }
        
        return issues
    }
    
    func lintNote(_ db: StoreTransaction, nid: String) throws -> [LintIssue] {
        checked(try lintNote(db, nid: nid, index: corpusIndex(db)))
    }
    
    func lintAll(_ db: StoreTransaction) throws -> [LintIssue] {
        let index = try corpusIndex(db)
        var issues: [LintIssue] = []
        
        for nid in index.ids.sorted() {
            issues.append(contentsOf: try lintNote(db, nid: nid, index: index))
        }
        
        for rule in rules.corpusDBRules {
            issues.append(contentsOf: try rule.check(db, tuning).map { finding in
                corpusIssue(code: rule.code, severity: rule.severity.rawValue, finding)
            })
        }
        
        return checked(issues)
    }
    
    func corpusIssue(
        code: String,
        severity: String,
        _ finding: LintFinding
    ) -> LintIssue {
        guard let target = finding.target else {
            return LintIssue(
                "error",
                "lint-rule-untargeted",
                "corpus rule '\(code)' emitted a finding with no target: a dismissal "
                + "identity cannot be formed, so the finding is unanswerable; the rule "
                + "must declare `.corpus(<stable key>)`. finding: \(finding.message)",
                .corpus("rule:\(code)"),
                key: finding.message
            )
        }
        
        return LintIssue(severity, code, finding.message, target, key: finding.key)
    }
    
    func checked(_ issues: [LintIssue]) -> [LintIssue] {
        var seen = Set<String>()
        var checkedIssues: [LintIssue] = []
        
        for issue in issues {
            let identity = "\(issue.target.storageKey)\u{0}\(issue.code)\u{0}\(issue.key ?? "")"
            
            if seen.insert(identity).inserted {
                checkedIssues.append(issue)
                continue
            }
            
            let keyDescription = issue.key.map { key in "key '\(key)'" }
                ?? "no key: a rule with several findings per target must declare one"
            
            checkedIssues.append(
                LintIssue(
                    "error",
                    "lint-rule-identity-collision",
                    "lint rule '\(issue.code)' reported two findings sharing one identity on "
                    + "'\(issue.target.subject)' (\(keyDescription)): a keep-decision on either "
                    + "would silently hide the other. dropped: \(issue.message)",
                    issue.target,
                    key: "collision:\(issue.code):\(issue.key ?? "")"
                )
            )
        }
        
        return checkedIssues
    }
    
    // MARK: - Private
    /// Every warning with the dismissals that bear on it, and whether it is still to be asked.
    private func judged(_ db: StoreTransaction, _ issues: [LintIssue]) throws -> [(issue: LintIssue, isOffered: Bool)] {
        let judge = try DismissalJudge(db, genes: brain.genes)
        var shapes: [String: (words: Int, sections: Int)] = [:]
        
        return try issues.map { issue in
            guard issue.severity == LintSeverity.warn.rawValue else { return (issue, true) }
            
            let verdict: DismissalVerdict
            
            switch issue.target {
            case let .corpus(key):
                verdict = judge.verdict(on: issue.finding, ofCorpus: key)
            
            case let .note(noteId):
                let shape = try shapes[noteId] ?? FetchNoteShapeOperation(nid: noteId).execute(db)
                
                shapes[noteId] = shape
                verdict = judge.verdict(
                    on: issue.finding,
                    ofNote: noteId,
                    wordCount: shape.words,
                    sectionCount: shape.sections
                )
            }
            
            return (issue.with(dismissals: verdict.dismissals), verdict.isOffered)
        }
    }
    
    /// One spelling of the corpus read, so a single-note lint and a full pass score against the same thresholds.
    private func corpusIndex(_ db: StoreTransaction) throws -> LintCorpusIndex {
        let costs = try ReadingLedger(brain).costs(db, at: Int(Date().timeIntervalSince1970))
        
        return try FetchLintCorpusIndexOperation(
            oversizedWords: tuning.oversizedWords,
            growthMinDatedSections: tuning.growthMinDatedSections,
            wordsPerOpening: Dictionary(uniqueKeysWithValues: costs.map { cost in (cost.noteId, cost.wordsPerOpening) })
        )
            .execute(db)
    }
    
    private func lintNote(
        _ db: StoreTransaction,
        nid: String,
        index: LintCorpusIndex
    ) throws -> [LintIssue] {
        guard try NoteExistsOperation(nid: nid).execute(db) else {
            return [LintIssue("error", "missing", "note not in db: \(nid)", .note(nid))]
        }
        
        let relativePath = brain.layout.relativeFile(forId: nid)
        let path = brain.layout.file(forId: nid)
        
        if !FileManager.default.fileExists(atPath: path.path) {
            return [LintIssue("error", "file-missing", "file does not exist: \(relativePath)", .note(nid))]
        }
        
        let reading: NoteReading
        do {
            reading = try noteFile.requireNote(at: path)
        } catch {
            return [LintIssue("error", "file-unreadable", "\(error)", .note(nid))]
        }
        
        let note = NoteLintInput(
            nid: nid,
            frontmatter: reading.document,
            body: reading.body,
            document: rules.document(nid: nid, body: reading.body)
        )
        var issues = reading.faults.map { fault in
            LintIssue("error", "file-fault", "\(relativePath) \(fault)", .note(nid), key: "line:\(fault.line)")
        }
        
        issues.append(
            contentsOf: engine.run(rules.documentRules, over: note.document).map { output in
                LintIssue(
                    output.severity.rawValue,
                    output.code,
                    output.message,
                    output.target,
                    key: output.key
                )
            }
        )
        
        for rule in rules.noteRules {
            issues.append(contentsOf: rule.check(note, index).map { finding in
                LintIssue(
                    rule.severity.rawValue,
                    rule.code,
                    finding.message,
                    finding.target ?? .note(nid),
                    key: finding.key
                )
            })
        }
        
        for rule in rules.noteDBRules {
            issues.append(contentsOf: try rule.check(db, brain, note: note).map { finding in
                LintIssue(
                    rule.severity.rawValue,
                    rule.code,
                    finding.message,
                    finding.target ?? .note(nid),
                    key: finding.key
                )
            })
        }
        
        return issues
    }
}
