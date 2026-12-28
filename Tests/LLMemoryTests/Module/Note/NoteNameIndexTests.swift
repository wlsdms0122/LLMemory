//
//  NoteNameIndexTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/25/26.
//

@testable import LLMemory
import Testing

@Suite("NoteNameIndex Tests")
struct NoteNameIndexTests {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Test
    @Test("one edit away is found wherever the edit is", arguments: [
        "xarbor.lamp", "harbo.lamp", "harbor.lam", "harbor.lampx", "harbor.lxmp", "harborx.lamp", "arbor.lamp", "harborlamp"
    ])
    func findsOneEditAnywhere(token: String) {
        // Given
        let sut = NoteNameIndex(["harbor.lamp", "harbor.orchard", "river.lamp"])
        
        // When
        
        // Then
        #expect(Set(sut.addresses.ids(oneEditFrom: token)) == ["harbor.lamp"])
    }
    
    @Test("the same spelling and one two edits away are not one edit away", arguments: ["harbor.lamp", "harbor.la", "xarbor.lamx"])
    func leavesOutOtherDistances(token: String) {
        // Given
        let sut = NoteNameIndex(["harbor.lamp", "river.stone"])
        
        // When
        
        // Then
        #expect(sut.addresses.ids(oneEditFrom: token).isEmpty)
    }
    
    @Test("last labels are held apart from the branches they are in")
    func readsLastLabelsAlone() {
        // Given
        let sut = NoteNameIndex(["harbor.old-lamp", "river.old-lamp", "river.lamp-post"])
        
        // When
        
        // Then
        #expect(Set(sut.ids(named: "old-lamp")) == ["harbor.old-lamp", "river.old-lamp"])
        #expect(sut.lastLabels.ids(startingWith: "lamp-") == ["river.lamp-post"])
        #expect(Set(sut.lastLabels.ids(endingWith: "-lamp")) == ["harbor.old-lamp", "river.old-lamp"])
    }
    
    // MARK: - Public
    // MARK: - Private
}
