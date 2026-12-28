//
//  RepeatedFinding.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Collapsing a rule that fires many times into one finding. A rule that
/// reports per line would otherwise report a note twenty times over the same
/// defect, and twenty findings sharing one identity are twenty findings nobody
/// can answer separately.
struct RepeatedFinding {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    /// Groups items by subject, keeping subjects in order of first appearance. A rule that hits several lines of one
    /// note can then report it once, since findings sharing one identity cannot be answered separately.
    func groupBySubject<Item, Subject: Hashable>(
        _ items: [Item],
        by subject: (Item) -> Subject
    ) -> [(subject: Subject, items: [Item])] {
        var groups: [(subject: Subject, items: [Item])] = []
        var places: [Subject: Int] = [:]
        
        for item in items {
            let subject = subject(item)
            
            if let place = places[subject] {
                groups[place].items.append(item)
            } else {
                places[subject] = groups.count
                groups.append((subject, [item]))
            }
        }
        
        return groups
    }
    
    func repeatSuffix(_ lineNumbers: [Int]) -> String {
        guard lineNumbers.count > 1 else { return "" }
        
        let rest = lineNumbers.dropFirst().map(String.init).joined(separator: ", ")
        
        return " (+\(lineNumbers.count - 1) more at line\(lineNumbers.count > 2 ? "s" : "") \(rest))"
    }
    
    // MARK: - Private
}
