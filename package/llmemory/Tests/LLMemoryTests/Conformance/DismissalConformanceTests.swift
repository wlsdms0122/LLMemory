//
//  DismissalConformanceTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/29/26.
//

import Foundation
@testable import LLMemory
import Testing

@Suite("LLMEMORY-11 Conformance Tests")
struct DismissalConformanceTests {
    // MARK: - Property
    private static let cases = ConformanceCase.all(of: "LLMEMORY-11")
    
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a finding is offered or not as the case says, with what was decided before", arguments: cases)
    func conforms(to sut: ConformanceCase) throws {
        // Given
        let replay = ConformanceReplay(home: home)
        
        // When & Then
        try replay.run(sut) { expectation, db, now in
            let subject = try #require(expectation.about)
            let asked = try #require(expectation.of)
            let found = try expectation.closed == true
                ? closed(db, about: subject)
                : offered(db, about: subject, at: now)
            let told = found
                .filter { finding, _ in asked.contains(finding) }
                .mapValues { dismissals in
                    dismissals.map { dismissal in
                        ConformanceCase.Expectation.Dismissal(dismissal, from: ConformanceReplay.start)
                    }
                }
            
            #expect(told == expectation.offered)
        }
    }
    
    // MARK: - Public
    // MARK: - Private
    private func offered(_ db: StoreTransaction, about subject: String, at now: Int) throws -> [String: [PastDismissal]] {
        var found = try warnings(db, about: subject, includeDismissed: false)
        
        if let split = try home.candidateDetector.splitCandidates(db).first(where: { candidate in candidate.id == subject }) {
            found["split"] = split.dismissals
        }
        if let costly = try home.candidateDetector.costlyCandidates(db, at: now)
            .first(where: { candidate in candidate.id == subject }) {
            found["costly"] = costly.dismissals
        }
        
        return found
    }
    
    private func closed(_ db: StoreTransaction, about subject: String) throws -> [String: [PastDismissal]] {
        let offered = try warnings(db, about: subject, includeDismissed: false)
        
        return try warnings(db, about: subject, includeDismissed: true)
            .filter { finding, _ in offered[finding] == nil }
    }
    
    /// A code that several findings have is told of by each, one after the other.
    private func warnings(
        _ db: StoreTransaction,
        about subject: String,
        includeDismissed: Bool
    ) throws -> [String: [PastDismissal]] {
        try home.lintScanner
            .scan(db, id: nil, code: nil, severity: "warn", limit: nil, includeDismissed: includeDismissed)
            .filter { issue in issue.target.subject == subject }
            .reduce(into: [:]) { found, issue in found["lint:\(issue.code)", default: []] += issue.dismissals }
    }
}
