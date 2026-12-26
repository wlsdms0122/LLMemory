//
//  PathCollisionRule.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct PathCollisionRule: NoteLintRule {
    // MARK: - Property
    let code = "path-collision"
    let severity = LintSeverity.error
    
    private let sectionEdit = SectionEdit()
    
    // MARK: - Initializer
    // MARK: - Public
    func check(_ note: NoteLintInput, _ index: LintCorpusIndex) -> [LintFinding] {
        sectionEdit.findPathCollisions(note.body).map { collision in
            .init(
                "section path collision: \(collision.display()) — no operation can tell them apart; "
                    + "give them different titles in the file, then run `index build`",
                key: "path:\(collision.path.display())"
            )
        }
    }
    
    // MARK: - Private
}
