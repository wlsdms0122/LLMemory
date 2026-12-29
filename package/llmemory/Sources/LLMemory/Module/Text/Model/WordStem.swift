//
//  WordStem.swift
//  LLMemory
//
//  Created by JSilver on 12/29/26.
//

/// The beginning that the forms of a word share, and the words it was cut from.
struct WordStem: Sendable, Equatable {
    // MARK: - Property
    let text: String
    /// The words as they were asked for, or the stem alone where what was cut off can only have been an ending.
    var words: [String]
    
    // MARK: - Initializer
    // MARK: - Public
    // MARK: - Private
}
