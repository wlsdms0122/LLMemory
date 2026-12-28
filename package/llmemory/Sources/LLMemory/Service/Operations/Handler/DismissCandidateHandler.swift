//
//  DismissCandidateHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct DismissCandidateHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "record a *keep* decision for a consolidation candidate: \"reviewed, leave this note as-is\". "
        + "Habituation: the candidate stops re-surfacing until the note's shape diverges past an accumulating "
        + "threshold (each dismissal deepens it) or a corpus-wide reorg reopens it. No file edit; affects only "
        + "the candidate channel, never retrieval.",
        fields: [
            .required("id", unless: "target", role: .noteId, "target note id (note-db findings)"),
            .optional("target", role: .text, "for a corpus-db lint warn (`query lint` printed db=corpus): the "
                + "`subject` it reported, e.g. `tag-pair:rate|finance`. Mutually exclusive with `id`, because "
                + "a corpus fact belongs to no note, so it is not addressable by one."),
            .required("kind", role: .text, "`split`, `costly`, or `lint:<code>` for a lint warn you reviewed and are keeping "
                + "(e.g. lint:dangling-note-ref). Errors are not dismissible."),
            .optional("finding", role: .text, "for a lint kind: the finding you reviewed (the message, or any "
                + "substring that picks it out. Required when the target carries more than one "
                + "finding of that code, so a keep-decision answers one judgment instead of "
                + "silencing the whole code on that target."),
            .optional("reason", role: .text, "why it's being kept (recorded for audit + shown if it re-surfaces)")
        ],
        example: ##"{"op":"dismiss_candidate","id":"my-note","kind":"split","reason":"one cohesive subject; size alone is no reason to split"}"##
    )
    
    let lint: any LintScanning
    
    private let noteExistence = NoteExistence()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let kind = operation["kind"] as? String ?? ""
        let hasId = !((operation["id"] as? String) ?? "").isEmpty
        let hasTarget = !((operation["target"] as? String) ?? "").isEmpty
        
        if hasId && hasTarget {
            return "pass `id` (note-db) or `target` (corpus-db), not both: a finding has one target"
        }
        
        if let code = LintDismissalKind(rawValue: kind)?.code {
            if !lint.dismissibleCodes.contains(code) {
                let known = lint.dismissibleCodes.sorted().joined(separator: ", ")
                
                return lint.errorCodes.contains(code)
                    ? "lint code '\(code)' is an error, not a warn. Invariant violations are not dismissible; fix it"
                    : "unknown dismissible lint code: \(code) (warns: \(known))"
            }
            
            let target: LintTarget = hasTarget
                ? .corpus(try operation.text("target"))
                : .note((operation["id"] as? String) ?? "")
            let allFindings = try lint.scan(db, id: nil, code: code, severity: nil, limit: nil, includeDismissed: true)
            let liveFindings = allFindings.filter { issue in issue.target == target }
            
            if liveFindings.isEmpty {
                let subjects = Set(
                    allFindings.map { issue in "\(issue.target.db):\(issue.target.subject)" }
                ).sorted()
                let shown = subjects.prefix(5).joined(separator: ", ")
                let more = subjects.count > 5 ? " +\(subjects.count - 5) more" : ""
                
                return "no live '\(code)' finding on \(target.db) '\(target.subject)', so there is nothing to dismiss"
                    + (shown.isEmpty ? "" : " (live subjects: \(shown)\(more))")
            }
            
            let selector = (operation["finding"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            
            if let selector, !selector.isEmpty {
                let hits = liveFindings.filter { issue in issue.message.contains(selector) }
                
                if hits.isEmpty {
                    return "no '\(code)' finding on \(target.subject) contains \"\(selector.prefix(60))\", so "
                        + "dismiss the finding you actually reviewed"
                }
                
                if hits.count > 1 {
                    return "that `finding` selector is ambiguous: \(hits.count) '\(code)' findings on "
                        + "\(target.subject) match; give a longer substring"
                }
            } else if liveFindings.count > 1 {
                return "\(target.subject) has \(liveFindings.count) '\(code)' findings, so pass `finding` to say which "
                    + "one you reviewed; dismissing the code outright would bury the others "
                    + "(and any added later)"
            }
            
            if hasTarget { return nil }
        } else if !DismissalPolicy.dismissibleKinds.contains(kind) {
            return "invalid candidate kind: \(kind) (dismissible: "
                + "\(DismissalPolicy.dismissibleKinds.sorted().joined(separator: " | ")) | lint:<warn-code>)"
        } else if hasTarget {
            return "`target` is for corpus-db lint warns only. '\(kind)' is a note candidate, use `id`"
        }
        
        return try noteExistence.rejectionForUnknown(operation["id"] as? String ?? "", db: db)
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let target: LintTarget = if let subject = operation["target"] as? String, !subject.isEmpty {
            .corpus(subject)
        } else {
            .note(try operation.text("id"))
        }
        let kind = try operation.text("kind")
        var finding = ""
        
        if let code = LintDismissalKind(rawValue: kind)?.code {
            let liveFindings = try lint.scan(
                db,
                id: nil,
                code: code,
                severity: nil,
                limit: nil,
                includeDismissed: true
            )
                .filter { issue in issue.target == target }
            let selector = (operation["finding"] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let matched = if let selector, !selector.isEmpty {
                liveFindings.first { issue in issue.message.contains(selector) }
            } else {
                liveFindings.count == 1 ? liveFindings.first : nil
            }
            
            guard let matched else {
                throw OperationError.findingVanished(code: code, subject: target.subject)
            }
            
            finding = FindingFingerprint(of: matched.dismissalKey).rawValue
        }
        
        let reason = operation["reason"] as? String
        let ids: [String]
        
        switch target {
        case let .note(noteId):
            try RecordNoteDismissalOperation(noteId: noteId, kind: kind, finding: finding, reason: reason, now: now)
                .execute(db)
            
            ids = [noteId]
        
        case let .corpus(key):
            try RecordCorpusDismissalOperation(targetKey: key, kind: kind, finding: finding, reason: reason, now: now)
                .execute(db)
            
            ids = []
        }
        
        return [
            "status": "ok",
            "ids": ids,
            "note": "dismissed \(kind) candidate on \(target.db) '\(target.subject)'"
        ]
    }
    
    // MARK: - Private
}
