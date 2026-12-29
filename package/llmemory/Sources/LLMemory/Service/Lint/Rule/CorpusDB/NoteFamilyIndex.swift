//
//  NoteFamilyIndex.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Reads fragment families from the corpus. Connected components of `sibling` edges come first, and the naming
/// convention only places notes that are in no component. A name group that overlaps a component adds its loose notes
/// to it and never forms its own family. This keeps members that share a longer prefix from being read again as a
/// phantom sub-family.
struct NoteFamilyIndex {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func families(_ db: StoreTransaction, minFamily: Int) throws -> [NoteFamily] {
        let graph = try FetchFamilyGraphOperation().execute(db)
        let allIds = Set(graph.notes)
        var adjacency: [String: [String]] = [:]
        
        for link in graph.siblings {
            guard allIds.contains(link.source), allIds.contains(link.destination) else { continue }
            
            adjacency[link.source, default: []].append(link.destination)
            adjacency[link.destination, default: []].append(link.source)
        }
        
        var components: [[String]] = []
        var componentOf: [String: Int] = [:]
        var visited: Set<String> = []
        
        for start in adjacency.keys.sorted() {
            guard !visited.contains(start) else { continue }
            
            var component: [String] = []
            var stack = [start]
            
            while let node = stack.popLast() {
                guard !visited.contains(node) else { continue }
                
                visited.insert(node)
                component.append(node)
                stack.append(contentsOf: adjacency[node] ?? [])
            }
            
            component.sort()
            
            for id in component { componentOf[id] = components.count }
            
            components.append(component)
        }
        
        var grouped: [String: [String]] = [:]
        
        // By name, notes only look like the parts of one text when they are in one branch. Notes named by a date were
        // each written in their own time, and are a series.
        for id in graph.notes {
            let labels = id.split(separator: ".").map(String.init)
            
            guard let leaf = labels.last,
                let cut = leaf.lastIndex(of: "-"),
                !isDate(leaf[leaf.index(after: cut)...])
            else { continue }
            
            let stem = String(leaf[leaf.startIndex..<cut])
            
            guard stem.count >= 4, stem.contains("-") else { continue }
            
            grouped["\(labels.dropLast().joined(separator: "."))\u{0}\(stem)", default: []].append(id)
        }
        
        var absorbed: [Int: Set<String>] = [:]
        var pure: [[String]] = []
        
        for (_, members) in grouped.sorted(by: { lhs, rhs in lhs.key < rhs.key }) {
            var hits: [Int: Int] = [:]
            
            for member in members {
                if let component = componentOf[member] { hits[component, default: 0] += 1 }
            }
            
            if let target = hits.max(by: { lhs, rhs in
                (lhs.value, -lhs.key) < (rhs.value, -rhs.key)
            })?.key {
                for member in members where componentOf[member] == nil {
                    absorbed[target, default: []].insert(member)
                }
            } else if members.count >= minFamily {
                pure.append(members.sorted())
            }
        }
        
        var citing: [String: Set<String>] = [:]
        
        for link in graph.references { citing[link.destination, default: []].insert(link.source) }
        
        var families: [NoteFamily] = []
        
        for (index, component) in components.enumerated() {
            let members = (component + Array(absorbed[index] ?? [])).sorted()
            families.append(makeFamily(members, allIds: allIds, citing: citing))
        }
        
        families.append(contentsOf: pure.map { members in makeFamily(members, allIds: allIds, citing: citing) })
        
        return families.sorted { lhs, rhs in
            (lhs.stem ?? "", lhs.key) < (rhs.stem ?? "", rhs.key)
        }
    }
    
    func unlinkedMembers(_ db: StoreTransaction, _ family: NoteFamily) throws -> [String] {
        let inFamily = Set(family.members).union(family.index.map { index in [index] } ?? [])
        var unlinked: [String] = []
        
        for member in family.members {
            let neighbours = try FetchDeliberateNeighborsOperation(noteId: member).execute(db)
            
            if neighbours.contains(where: { other in inFamily.contains(other) }) { continue }
            
            unlinked.append(member)
        }
        
        return unlinked
    }
    
    // MARK: - Private
    private func makeFamily(
        _ members: [String],
        allIds: Set<String>,
        citing: [String: Set<String>]
    ) -> NoteFamily {
        let stem = commonStem(of: members)
        let named = stem.flatMap { stem in allIds.contains(stem) ? stem : nil }
        
        return NoteFamily(stem: stem, members: members, index: named ?? noteCitingAll(of: members, citing: citing))
    }
    
    /// The note that leads to every member, which may be one of them.
    private func noteCitingAll(of members: [String], citing: [String: Set<String>]) -> String? {
        let citingEach = members.map { member in citing[member, default: []].union([member]) }
        
        guard let first = citingEach.first else { return nil }
        
        return citingEach.dropFirst().reduce(first) { common, sources in common.intersection(sources) }.min()
    }
    
    /// A year with a month at least, such as `2607` or `260701`.
    private func isDate(_ name: Substring) -> Bool {
        name.count >= 4 && name.allSatisfy { character in character.isASCII && character.isNumber }
    }
    
    private func commonStem(of ids: [String]) -> String? {
        guard var prefix = ids.first else { return nil }
        
        for id in ids.dropFirst() {
            while id != prefix && !id.hasPrefix(prefix + "-") {
                guard let cut = prefix.lastIndex(of: "-") else { return nil }
                
                prefix = String(prefix[prefix.startIndex..<cut])
            }
        }
        
        guard prefix.count >= 4, prefix.contains("-") else { return nil }
        
        return prefix
    }
}
