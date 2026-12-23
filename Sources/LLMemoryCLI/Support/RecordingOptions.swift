//
//  RecordingOptions.swift
//  LLMemoryCLI
//
//  Created by JSilver on 12/23/26.
//

import ArgumentParser

struct RecordingOptions: ParsableArguments {
    // MARK: - Property
    @Flag(
        name: .long,
        help: ArgumentHelp(
            "Leave no trace of this query.",
            discussion: """
                The answer is the same. Nothing is written: no event, no hit \
                count, no priming for later searches, and nothing for links to \
                learn from. For looking around without being part of the use.
                """
        )
    )
    private var noRecord: Bool = false
    
    var recordsUse: Bool { !noRecord }
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
