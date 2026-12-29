//
//  OperationsResultBlocks.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import LLMemory

/// Plain rendering of apply and dry-run results. Both report the status, any rejected index, removed sections,
/// dangling citations and governing notes. Only apply results list what recovery failed on.
struct OperationsResultBlocks {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func blocks(of result: OperationsResult) -> [PlainBlock] {
        var blocks: [PlainBlock] = [
            .text(result.status == "ok"
                ? "ok  (\(result.operationResults.count) ops)"
                : "\(result.status)\(result.error.isEmpty ? "" : ": \(result.error)")")
        ]
        
        if let rejectedIndex = result.rejectedIndex {
            blocks.append(.text("rejected_index: \(rejectedIndex)"))
        }
        
        if !result.recoveryFailed.isEmpty {
            blocks.append(
                .text("recovery_failed: \(result.recoveryFailed.joined(separator: ", "))")
            )
        }
        
        return blocks
            + self.blocks(of: result.removedSections)
            + self.blocks(of: result.danglingCitations)
            + self.blocks(of: result.standingFlags)
            + GoverningNoteBlocks().blocks(of: result.governedBy)
    }
    
    func blocks(of result: OperationsDryRunResult) -> [PlainBlock] {
        let suffix = result.operationCount.map { count in "  (\(count) ops)" } ?? ""
        var blocks: [PlainBlock] = []
        
        if let error = result.error, !error.isEmpty {
            blocks.append(.text("\(result.status): \(error)\(suffix)"))
        } else {
            blocks.append(.text("\(result.status)\(suffix)"))
        }
        
        if let rejectedIndex = result.rejectedIndex {
            blocks.append(.text("rejected_index: \(rejectedIndex)"))
        }
        
        return blocks
            + self.blocks(of: result.removedSections)
            + self.blocks(of: result.danglingCitations)
            + self.blocks(of: result.standingFlags)
            + GoverningNoteBlocks().blocks(of: result.governedBy)
    }
    
    // MARK: - Private
    private func blocks(of flags: [StandingFlag]) -> [PlainBlock] {
        flags.map { flag in
            .text("\(flag.id) is still flagged \(flag.kind)\(flag.reason.map { reason in ": \(reason)" } ?? ""); `resolve_flag` takes it off")
        }
    }
    
    private func blocks(of sections: [RemovedSection]) -> [PlainBlock] {
        sections.map { removed in
            .text("\(removed.id) loses the section \(removed.section) too; put back what of it still holds")
        }
    }
    
    private func blocks(of citations: [DanglingCitation]) -> [PlainBlock] {
        citations.map { citation in
            .text("\(citation.id) still cites \(citation.cites), which is a note no more; mend its text")
        }
    }
}
