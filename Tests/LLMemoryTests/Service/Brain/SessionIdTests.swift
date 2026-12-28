//
//  SessionIdTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/15/26.
//

@testable import LLMemory
import Testing

@Suite("SessionId Tests")
struct SessionIdTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("an empty string is not a session: it is the same absence as no string at all")
    func emptyIsAbsence() {
        // Given
        
        // When
        
        // Then
        #expect(SessionId("") == nil)
        #expect(SessionId(nil) == nil)
    }
    
    @Test("anything else is carried through unchanged")
    func nonEmptyIsCarried() {
        // Given
        
        // When
        
        // Then
        #expect(SessionId("task-a")?.rawValue == "task-a")
        #expect(SessionId(" ")?.rawValue == " ", "only emptiness is absence (whitespace is a caller's choice)")
    }
    
    // MARK: - Public
    // MARK: - Private
}
