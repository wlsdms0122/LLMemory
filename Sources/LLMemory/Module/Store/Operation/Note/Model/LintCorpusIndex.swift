//
//  LintCorpusIndex.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct LintCorpusIndex {
    // MARK: - Property
    let ids: Set<String>
    let names: NoteNameIndex
    let tagAliases: [String: String]
    // The thresholds a note rule judges size and growth by, resolved when
    // the corpus was read. Values, not the Config that answers them: a live
    // reference would let a write scope swap the cache mid-pass and score the
    // last note of a run against a different bar than the first.
    let oversizedWords: Int
    let growthMinDatedSections: Int
    /// How many words an opening of a note gave back, on average. A note not opened is not here.
    let wordsPerOpening: [String: Double]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
