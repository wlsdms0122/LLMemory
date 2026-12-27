//
//  UpkeepIndependenceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/23/26.
//

import Foundation
@testable import LLMemory
import Testing

/// LLMEMORY-1 proves that what is learned does not depend on when upkeep runs. This holds the implementation to it on
/// records nobody chose.
@Suite("Upkeep Independence Tests")
struct UpkeepIndependenceTests {
    private struct Random: RandomNumberGenerator {
        // MARK: - Property
        private var state: UInt64
        
        // MARK: - Initializer
        init(seed: UInt64) {
            state = seed
        }
        
        // MARK: - Public
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var mixed = state
            mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
            mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
            
            return mixed ^ (mixed >> 31)
        }
        
        // MARK: - Private
    }
    
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("upkeep at any times leaves the links that no upkeep would", arguments: UInt64(1) ... 12)
    func upkeepChangesNothing(seed: UInt64) async throws {
        // Given
        var random = Random(seed: seed)
        let record = record(using: &random)
        let times = record.compactMap { event in event["at"] as? Int }
        let end = times.max()! + 901
        let upkeep = times.flatMap { time in
            (0 ..< 2).map { _ in ["at": time + Int.random(in: 0 ... 900, using: &random), "upkeep": true] as [String: Any] }
        }
        
        // When
        let alone = try await links(after: record, at: end)
        let kept = try await links(after: record + upkeep, at: end)
        
        // Then
        #expect(!alone.isEmpty)
        #expect(alone == kept)
    }
    
    @Test("a note that was away for a while has the links it would have had", arguments: UInt64(1) ... 12)
    func beingAwayChangesNothing(seed: UInt64) async throws {
        // Given
        var random = Random(seed: seed)
        let before = [["at": 0, "read": ["away", "n0", "n1"]], ["at": 1_000, "read": ["away", "n2"]], ["at": 2_000, "propose": ["away", "n3"]],
                      ["at": 3_000, "assert": ["away", "n4"], "kind": "supersedes"]] as [[String: Any]]
        // Short enough that what was learned before is not all forgotten by its end.
        let meanwhile = record(using: &random).prefix(12).map { event in event.merging(["at": event["at"] as! Int + 5_000]) { _, at in at } }
        let end = meanwhile.compactMap { event in event["at"] as? Int }.max()! + 7_201
        let content = "---\ntitle: away\npriority: lazy\ntags: [tech]\nsummary: away\n---\n\nwords\n"
        let gone: [[String: Any]] = [["at": 4_000, "remove": "cortex/away.md"], ["at": 4_000, "reading": true]]
        let readings = (0 ..< 5).map { _ in ["at": Int.random(in: 5_000 ..< end, using: &random), "reading": true] as [String: Any] }
        let back: [[String: Any]] = [["at": end, "write": "cortex/away.md", "content": content], ["at": end, "reading": true]]
        
        // When
        let stayed = try await links(after: before + meanwhile + back, at: end)
        let returned = try await links(after: before + gone + meanwhile + readings + back, at: end)
        
        // Then
        #expect(stayed.contains { link in link.contains("away") && !link.contains("supersedes") }, "\(stayed)")
        #expect(stayed == returned)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Reads and changes whose times fall on both sides of the window gap, with gains near the forget floor.
    private func record(using random: inout Random) -> [[String: Any]] {
        var notes = (0 ..< 8).map { index in "n\(index)" }
        var made = 0
        var time = 0
        
        return (0 ..< 40).map { _ in
            time += [60, 400, 850, 901, 1_000, 5_000, 30_000].randomElement(using: &random)!
            
            var event: [String: Any] = ["at": time]
            let picked = Array(notes.shuffled(using: &random).prefix(Int.random(in: 2 ... 6, using: &random)))
            
            switch Int.random(in: 0 ..< 20, using: &random) {
            case 0 where notes.count > 4:
                event["merge"] = picked[0]
                event["into"] = picked[1]
                notes.removeAll { note in note == picked[0] }
            
            case 1, 2:
                made += 1
                event["rename"] = picked[0]
                event["into"] = "m\(made)"
                notes.removeAll { note in note == picked[0] }
                notes.append("m\(made)")
            
            case 3:
                event["propose"] = Array(picked.prefix(2))
            
            case 4:
                event["parameters"] = ["links.half_life_days": Double.random(in: 1 ... 3, using: &random)]
            
            case 5:
                event["show"] = picked
            
            case 6:
                event["parameters"] = ["activation.window_gap_sec": [60, 500, 900, 2_000, 7_200].randomElement(using: &random)!]
            
            default:
                event["read"] = picked
                event["session"] = ["x", "y"].randomElement(using: &random)!
            }
            
            return event
        }
    }
    
    private func links(after events: [[String: Any]], at end: Int) async throws -> [String] {
        let ordered = events.enumerated()
            .sorted { lhs, rhs in
                (lhs.element["at"] as! Int, lhs.offset) < (rhs.element["at"] as! Int, rhs.offset)
            }
            .map(\.element)
        let json: [String: Any] = [
            "note": "random",
            "parameters": ["links.half_life_days": 1, "links.read_gain": 0.5, "links.forget_floor": 0.1],
            "events": ordered,
            "expect": [["at": end]]
        ]
        let sut = try JSONDecoder().decode(ConformanceCase.self, from: JSONSerialization.data(withJSONObject: json))
        let home = try await MemoryHome()
        var links: [String] = []
        
        // Shorter than a brain may be told to keep them, so that a record of a few days has some removed.
        try await Config.set(home.session, "record.retention_days", value: 1)
        
        try ConformanceReplay(home: home).run(sut) { _, db, now in
            links = try LinkReader(plasticity: home.plasticity).links(db, at: now)
                .map { weighed in
                    "\(weighed.link.source) \(weighed.link.destination) \(weighed.link.kind) \(weighed.strength ?? -1)"
                }
                .sorted()
        }
        
        return links
    }
}
