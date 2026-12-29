//
//  DismissalJudge.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

import Foundation

/// Tells whether a finding is still to be asked, from every dismissal of what it is about. A finding is offered while
/// at least one change it asks for is declined by no dismissal that stands.
struct DismissalJudge: Sendable {
    // MARK: - Property
    private let policy: DismissalPolicy
    private let ofNotes: [String: [Dismissal]]
    private let ofCorpus: [String: [Dismissal]]
    
    // MARK: - Initializer
    init(_ db: StoreTransaction, genes: Genes) throws {
        policy = DismissalPolicy(genes)
        ofNotes = Dictionary(grouping: try FetchNoteDismissalsOperation().execute(db), by: \.subject)
        ofCorpus = Dictionary(grouping: try FetchCorpusDismissalsOperation().execute(db), by: \.subject)
    }
    
    // MARK: - Public
    func verdict(on finding: Finding, ofNote noteId: String, wordCount: Int, sectionCount: Int) -> DismissalVerdict {
        verdict(on: finding, given: ofNotes[noteId] ?? []) { dismissal in
            policy.stands(dismissal, wordCount: wordCount, sectionCount: sectionCount)
        }
    }
    
    /// What is about no note has no size to outgrow, so a dismissal of it stands.
    func verdict(on finding: Finding, ofCorpus key: String) -> DismissalVerdict {
        verdict(on: finding, given: ofCorpus[key] ?? []) { _ in true }
    }
    
    // MARK: - Private
    private func verdict(
        on finding: Finding,
        given dismissals: [Dismissal],
        stands: (Dismissal) -> Bool
    ) -> DismissalVerdict {
        var left = finding.requestedChanges
        var past: [PastDismissal] = []
        
        for dismissal in dismissals {
            guard let kind = FindingKind(rawValue: dismissal.kind) else { continue }
            
            let declined = Finding(kind: kind, fingerprint: FindingFingerprint(rawValue: dismissal.finding))
                .requestedChanges
            
            if declined.isDisjoint(with: finding.requestedChanges) { continue }
            
            let isStanding = stands(dismissal)
            
            if isStanding { left.subtract(declined) }
            
            past.append(
                PastDismissal(
                    finding: dismissal.kind,
                    reason: dismissal.reason,
                    wordCount: dismissal.wordCount,
                    sectionCount: dismissal.sectionCount,
                    dismissedAt: dismissal.dismissedAt,
                    stands: isStanding
                )
            )
        }
        
        return DismissalVerdict(
            isOffered: !left.isEmpty,
            dismissals: past.sorted { lhs, rhs in
                lhs.dismissedAt == rhs.dismissedAt ? lhs.finding < rhs.finding : lhs.dismissedAt > rhs.dismissedAt
            }
        )
    }
}
