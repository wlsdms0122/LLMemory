//
//  String+Composition.swift
//  LLMemory
//
//  Created by JSilver on 12/30/26.
//

import Foundation

extension String {
    /// The text in Unicode Normalization Form C. The search index holds words in this form, so a text that is not in it
    /// meets nothing there: macOS writes the Hangul syllables of a file name as two or three letters each.
    var composed: String { precomposedStringWithCanonicalMapping }
}
