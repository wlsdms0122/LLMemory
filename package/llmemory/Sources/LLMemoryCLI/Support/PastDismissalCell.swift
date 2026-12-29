//
//  PastDismissalCell.swift
//  LLMemoryCLI
//
//  Created by JSilver on 12/29/26.
//

import Foundation
import LLMemory

/// The past dismissals of a finding as one cell of a table.
struct PastDismissalCell {
    // MARK: - Property
    static let header = "dismissed before"
    
    // MARK: - Initializer
    // MARK: - Public
    func text(_ dismissals: [PastDismissal]) -> String {
        dismissals.map { dismissal in
            var size = ""
            if let words = dismissal.wordCount, let sections = dismissal.sectionCount { size = " at \(words)w/\(sections)s" }
            
            return "\(dismissal.finding) \(DayStamp().dayString(dismissal.dismissedAt))\(size)"
                + (dismissal.stands ? "" : ", outgrown")
                + (dismissal.reason.map { reason in ": \(reason)" } ?? "")
        }
            .joined(separator: "; ")
    }
    
    // MARK: - Private
}
