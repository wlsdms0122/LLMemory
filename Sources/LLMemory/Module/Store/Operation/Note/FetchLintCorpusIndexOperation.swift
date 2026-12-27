//
//  FetchLintCorpusIndexOperation.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import SQLiteKit

/// Fetches the tag aliases and note ids for lint and bundles them with the given thresholds. What counts as a defect is
/// decided by `LintService`'s rules, so this only gathers data.
struct FetchLintCorpusIndexOperation: StoreReadOperation {
    // MARK: - Property
    typealias Parameter = (Int, Int, [String: Double])
    let oversizedWords: Int
    let growthMinDatedSections: Int
    let wordsPerOpening: [String: Double]
    
    // MARK: - Initializer
    init(oversizedWords: Int, growthMinDatedSections: Int, wordsPerOpening: [String: Double]) {
        self.oversizedWords = oversizedWords
        self.growthMinDatedSections = growthMinDatedSections
        self.wordsPerOpening = wordsPerOpening
    }
    
    // MARK: - Public
    func execute(_ db: Database) throws -> LintCorpusIndex {
        var aliases: [String: String] = [:]
        
        for row in try Row.fetchAll(db, sql: "SELECT alias, canonical FROM tag_aliases") {
            aliases[row["alias"]] = row["canonical"]
        }
        
        let ids = Set(try String.fetchAll(db, sql: "SELECT id FROM notes"))
        
        return LintCorpusIndex(
            ids: ids,
            names: NoteNameIndex(ids),
            tagAliases: aliases,
            oversizedWords: oversizedWords,
            growthMinDatedSections: growthMinDatedSections,
            wordsPerOpening: wordsPerOpening
        )
    }
    
    // MARK: - Private
}
