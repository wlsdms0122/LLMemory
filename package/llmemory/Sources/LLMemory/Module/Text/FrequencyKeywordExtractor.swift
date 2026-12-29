//
//  FrequencyKeywordExtractor.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct FrequencyKeywordExtractor: KeywordExtracting {
    // MARK: - Property
    private static let stopwords: Set<String> = [
        "그리고", "하지만", "그런데", "그래서", "그러면", "이게", "저게", "이거",
        "저거", "뭐야", "있어", "없어", "해줘", "해봐", "하자", "이렇게", "저렇게",
        "이런", "저런", "정도", "우리", "너가", "니가", "내가", "근데",
        "the", "and", "for", "with", "this", "that", "are", "was", "were", "will",
        "have", "has", "had", "been", "from", "not", "but", "can", "get", "got",
        "you", "your", "they", "them", "their", "our", "out", "off", "about",
        "just", "into", "what", "when", "where", "which", "than", "then"
    ]
    
    private static let wordRegex = NSRegularExpression.fixed(#"[\p{L}\p{N}][\p{L}\p{N}\p{M}]+"#)
    
    // MARK: - Initializer
    public init() { }
    
    // MARK: - Public
    public func keywords(in text: String, limit: Int) -> [String] {
        var frequency: [String: Int] = [:]
        var words: [String] = []
        let composed = text.composed
        let nsText = composed as NSString
        
        Self.wordRegex.enumerateMatches(
            in: composed,
            range: NSRange(location: 0, length: nsText.length)
        ) { match, _, _ in
            guard let match else { return }
            
            let word = nsText.substring(with: match.range).lowercased()
            
            if Self.stopwords.contains(word) { return }
            
            if frequency[word] == nil { words.append(word) }
            
            frequency[word, default: 0] += 1
        }
        
        // `sorted` does not promise to be stable, so the place in the text is compared too.
        let ranked = words.enumerated().sorted { lhs, rhs in
            let (left, right) = (frequency[lhs.element, default: 0], frequency[rhs.element, default: 0])
            
            return left != right ? left > right : lhs.offset < rhs.offset
        }
        
        return ranked.prefix(limit).map(\.element)
    }
    
    
    // MARK: - Private
}
