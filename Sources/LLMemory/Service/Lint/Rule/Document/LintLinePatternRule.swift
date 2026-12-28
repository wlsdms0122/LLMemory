//
//  LintLinePatternRule.swift
//  LLMemory
//
//  Created by JSilver on 8/8/26.
//

import Foundation

struct LintLinePatternRule: LintDocumentRule {
    // MARK: - Property
    let code: String
    let severity: LintSeverity
    let pattern: NSRegularExpression
    let message: @Sendable (Int, String) -> String
    
    private let repeated = RepeatedFinding()
    
    // MARK: - Initializer
    init(
        code: String,
        severity: LintSeverity,
        pattern: String,
        message: @escaping @Sendable (Int, String) -> String
    ) {
        self.code = code
        self.severity = severity
        self.pattern = NSRegularExpression.fixed(pattern)
        self.message = message
    }
    
    // MARK: - Public
    func check(_ document: LintDocument) -> [LintFinding] {
        let hits = document.contentLineIndices().filter { index in
            let nsLine = document.lines[index] as NSString
            
            return pattern.firstMatch(
                in: document.lines[index],
                range: NSRange(location: 0, length: nsLine.length)
            ) != nil
        }
        
        return repeated.groupBySubject(hits) { index in
            document.lines[index].trimmingCharacters(in: .whitespaces)
        }
        .map { text, lineIndices in
            let lineNumbers = lineIndices.map { index in index + 1 }
            
            return .init(
                message(lineNumbers[0], document.lines[lineIndices[0]])
                    + repeated.repeatSuffix(lineNumbers),
                key: "line:\(text)"
            )
        }
    }
    
    // MARK: - Private
}
