//
//  ProposeLinkTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("Propose Link Tests", .serialized)
struct ProposeLinkTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        home.createNote(id: "harbor")
        home.createNote(id: "orchard")
    }
    
    // MARK: - Test
    @Test("a confidence of true is refused, and one of 1 is taken")
    func confidenceIsANumber() throws {
        // Given
        
        // When
        let boolean = propose(confidence: true)
        let weightAfterBoolean = try home.linkWeight("harbor", "orchard", kind: .association)
        let integer = propose(confidence: 1)
        
        // Then
        #expect(boolean.status == "rejected")
        #expect(boolean.error.contains("confidence must be a number"))
        #expect(weightAfterBoolean == nil)
        #expect(integer.status == "ok", "\(integer.error)")
        #expect(try home.linkWeight("harbor", "orchard", kind: .association) != nil)
    }
    
    // MARK: - Public
    // MARK: - Private
    private func propose(confidence: Any) -> OperationsResult {
        home.apply(["op": "propose_link", "src": "harbor", "dst": "orchard", "confidence": confidence])
    }
}
