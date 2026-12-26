//
//  SetOverlapIndex.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// Sets of words, and which of them share many. Two sets that share at least a part of the smaller one also share one of
/// the smaller one's rarest words, so only sets that hold those are looked at (prefix filtering).
struct SetOverlapIndex: Sendable {
    // MARK: - Property
    /// The words of each set by number, a rarer word having a lower one.
    private let members: [[Int32]]
    private let holders: [[Int32]]
    
    // MARK: - Initializer
    init(_ sets: [Set<String>]) {
        var numbers: [String: Int32] = [:]
        var counts: [Int32] = []
        let numbered = sets.map { set in
            set.map { word in
                if let number = numbers[word] {
                    counts[Int(number)] += 1
                    return number
                }
                
                let number = Int32(counts.count)
                numbers[word] = number
                counts.append(1)
                return number
            }
        }
        var ranks = [Int32](repeating: 0, count: counts.count)
        
        for (rank, number) in counts.indices.sorted(by: { lhs, rhs in (counts[lhs], lhs) < (counts[rhs], rhs) }).enumerated() {
            ranks[number] = Int32(rank)
        }
        
        members = numbered.map { set in set.map { number in ranks[Int(number)] }.sorted() }
        holders = members.enumerated().reduce(into: Array(repeating: [], count: counts.count)) { holders, set in
            for word in set.element { holders[Int(word)].append(Int32(set.offset)) }
        }
    }
    
    // MARK: - Public
    func count(_ set: Int) -> Int {
        members[set].count
    }
    
    /// How many words two sets share.
    func overlap(_ left: Int, _ right: Int) -> Int {
        let (lhs, rhs) = (members[left], members[right])
        var (leftIndex, rightIndex, shared) = (0, 0, 0)
        
        while leftIndex < lhs.count && rightIndex < rhs.count {
            if lhs[leftIndex] == rhs[rightIndex] {
                shared += 1
                leftIndex += 1
                rightIndex += 1
            } else if lhs[leftIndex] < rhs[rightIndex] {
                leftIndex += 1
            } else {
                rightIndex += 1
            }
        }
        
        return shared
    }
    
    /// The sets that are alike with another one, told by how many words the two share and how many each has. Sets that are
    /// alike share at least `share` of the words of the smaller one.
    func alike(share: Double, _ isAlike: (_ shared: Int, _ count: Int, _ otherCount: Int) -> Bool) -> Set<Int> {
        var found = Set<Int>()
        
        for (set, words) in members.enumerated() where !words.isEmpty {
            // Rounded down by a hair, so that a product just above a whole number does not ask for one more.
            let needed = max(1, Int((share * Double(words.count) - 1e-9).rounded(.up)))
            var seen: Set<Int32> = [Int32(set)]
            
            for word in words.prefix(words.count - needed + 1) {
                for other in holders[Int(word)] where members[Int(other)].count >= words.count && seen.insert(other).inserted {
                    guard isAlike(overlap(set, Int(other)), words.count, members[Int(other)].count) else { continue }
                    
                    found.formUnion([set, Int(other)])
                }
            }
        }
        
        return found
    }
    
    // MARK: - Private
}
