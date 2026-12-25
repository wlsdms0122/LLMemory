//
//  NoteAffinity.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// How strongly each two notes belong together: the weight of their links, and at least a share of how alike their tags
/// are. Notes are named by their place in a list.
struct NoteAffinity: Sendable {
    // MARK: - Property
    /// What two notes with identical tags get when nothing stronger links them.
    private static let tagShare = 0.3
    private let linked: [[Int: Double]]
    private let tags: [Set<String>]
    private let places: [String: [Int]]
    
    // MARK: - Initializer
    init(tags: [Set<String>], links: [(first: Int, second: Int, weight: Double)]) {
        self.tags = tags
        places = tags.enumerated().reduce(into: [:]) { places, note in
            for tag in note.element { places[tag, default: []].append(note.offset) }
        }
        linked = links.reduce(into: Array(repeating: [:], count: tags.count)) { linked, link in
            linked[link.first][link.second, default: 0] += link.weight
            linked[link.second][link.first, default: 0] += link.weight
        }
    }
    
    // MARK: - Public
    /// The notes that belong with one, by place, with how strongly.
    func row(_ note: Int) -> [(column: Int, value: Double)] {
        var shared = [Int32](repeating: 0, count: tags.count)
        
        for tag in tags[note] {
            for other in places[tag] ?? [] { shared[other] += 1 }
        }
        
        let links = linked[note]
        
        return shared.indices.compactMap { other in
            guard other != note else { return nil }
            
            let count = Int(shared[other])
            let likeness = count == 0
                ? 0
                : Double(count) / Double(tags[note].count + tags[other].count - count) * Self.tagShare
            let value = max(links[other] ?? 0, likeness)
            
            return value > 0 ? (column: other, value: value) : nil
        }
    }
    
    // MARK: - Private
}
