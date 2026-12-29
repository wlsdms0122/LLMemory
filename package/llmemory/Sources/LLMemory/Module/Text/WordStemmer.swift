//
//  WordStemmer.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// Cuts a word to the beginning it shares with its other forms. Korean attaches particles and endings to the end of a
/// word, so what is left starts every form of it. It need not be a word by itself.
struct WordStemmer: Sendable {
    // MARK: - Property
    /// Most particles and endings are one or two syllables.
    private static let longestEnding = 2
    private static let shortestStem = 2
    
    private static let syllables: ClosedRange<Unicode.Scalar> = "\u{AC00}"..."\u{D7A3}"
    
    // MARK: - Initializer
    // MARK: - Public
    /// The stems of `words` in their order, each once.
    func stems(of words: [String]) -> [WordStem] {
        var stems: [WordStem] = []
        
        for word in words {
            let text = stem(of: word)
            let asked = endsInHangul(text) ? word : text
            
            if let place = stems.firstIndex(where: { stem in stem.text == text }) {
                if !stems[place].words.contains(asked) { stems[place].words.append(asked) }
            } else {
                stems.append(WordStem(text: text, words: [asked]))
            }
        }
        
        return stems
    }
    
    // MARK: - Private
    private func stem(of word: String) -> String {
        let scalars = word.unicodeScalars
        let ending = scalars.reversed().prefix(Self.longestEnding).prefix(while: Self.syllables.contains).count
        let length = max(scalars.count - ending, min(Self.shortestStem, scalars.count))
        
        return String(String.UnicodeScalarView(scalars.prefix(length)))
    }
    
    private func endsInHangul(_ word: String) -> Bool {
        word.unicodeScalars.last.map(Self.syllables.contains) ?? false
    }
}
