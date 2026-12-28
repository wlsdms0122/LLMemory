//
//  NoteNameIndex.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// Finds notes by how their ids are spelled: whole addresses, and last labels alone.
struct NoteNameIndex: Sendable {
    /// Ids in the order of a spelling read from its start, and in that of the same read from its end.
    struct Spellings: Sendable {
        private struct Entry: Sendable {
            let spelling: [UInt8]
            let id: String
        }
        
        // MARK: - Property
        private let forward: [Entry]
        private let backward: [Entry]
        private let distance = EditDistance()
        
        // MARK: - Initializer
        init(_ ids: Set<String>, spelling: (String) -> Substring) {
            let entries = ids.map { id in Entry(spelling: Array(spelling(id).utf8), id: id) }
            forward = Self.sorted(entries)
            backward = Self.sorted(
                entries.map { entry in Entry(spelling: entry.spelling.reversed(), id: entry.id) }
            )
        }
        
        // MARK: - Public
        func ids(startingWith text: String) -> [String] {
            entries(in: forward, startingWith: Array(text.utf8)).map(\.id)
        }
        
        func ids(endingWith text: String) -> [String] {
            entries(in: backward, startingWith: text.utf8.reversed()).map(\.id)
        }
        
        /// Those spelled one edit away. An edit leaves a half of the text whole, either the first or the last.
        func ids(oneEditFrom text: String) -> [String] {
            let spelling = Array(text.utf8)
            let half = spelling.count / 2
            let first = entries(in: forward, startingWith: Array(spelling.prefix(half)))
                .map { entry in (id: entry.id, spelling: entry.spelling) }
            let last = entries(in: backward, startingWith: spelling.suffix(half).reversed())
                .map { entry in (id: entry.id, spelling: Array(entry.spelling.reversed())) }
            
            return (first + last)
                .filter { entry in
                    abs(entry.spelling.count - spelling.count) <= 1
                        && distance.withinOne(String(decoding: entry.spelling, as: UTF8.self), text)
                }
                .map(\.id)
        }
        
        // MARK: - Private
        private static func sorted(_ entries: [Entry]) -> [Entry] {
            entries.sorted { lhs, rhs in lhs.spelling.lexicographicallyPrecedes(rhs.spelling) }
        }
        
        private func entries(in sorted: [Entry], startingWith text: [UInt8]) -> ArraySlice<Entry> {
            var low = 0
            var high = sorted.count
            
            while low < high {
                let middle = (low + high) / 2
                
                if sorted[middle].spelling.lexicographicallyPrecedes(text) { low = middle + 1 } else { high = middle }
            }
            
            return sorted[low...].prefix { entry in entry.spelling.starts(with: text) }
        }
    }
    
    // MARK: - Property
    let addresses: Spellings
    let lastLabels: Spellings
    private let idsByLastLabel: [Substring: [String]]
    
    // MARK: - Initializer
    init(_ ids: Set<String>) {
        addresses = Spellings(ids) { id in id[...] }
        lastLabels = Spellings(ids, spelling: NoteAddress.lastLabel)
        idsByLastLabel = Dictionary(grouping: ids, by: NoteAddress.lastLabel)
    }
    
    // MARK: - Public
    func ids(named label: Substring) -> [String] {
        idsByLastLabel[label] ?? []
    }
    
    // MARK: - Private
}
