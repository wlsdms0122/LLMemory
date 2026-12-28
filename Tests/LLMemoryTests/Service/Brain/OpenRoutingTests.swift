//
//  OpenRoutingTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/18/26.
//

import Foundation
@testable import LLMemory
import SQLiteKit
import Testing

@Suite("OpenRouting Tests", .serialized)
struct OpenRoutingTests {
    // MARK: - Property
    private let home: MemoryHome
    private let rival: BrainStore
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
        // Another store over the same brain contends for the fence as another process does.
        rival = try await BrainStore.open(
            SQLiteStorage(databaseURL: home.layout.db),
            layout: home.layout
        )
    }
    
    // MARK: - Test
    @Test("a read operation runs while another store holds the fence")
    func readsDoNotWaitForTheFence() async throws {
        // Given
        let release = Gate()
        let holder = await holdFence(until: release)
        
        // When
        let landed = Gate()
        let reader = Task.detached {
            _ = try await self.rival.run(CountEagerNotesOperation())
            
            landed.open()
        }
        
        // Then
        try await Task.sleep(for: .milliseconds(500))
        
        #expect(landed.isOpen, "the read waited on a fence it has no business taking")
        
        release.open()
        
        try await reader.value
        try await holder.value
    }
    
    @Test("a write operation waits for the fence another store holds")
    func writesWaitForTheFence() async throws {
        // Given
        let release = Gate()
        let holder = await holdFence(until: release)
        
        // When
        let landed = Gate()
        let writer = Task.detached {
            try await self.rival.run(
                SetMetaValueOperation(key: "probe", value: "landed")
            )
            
            landed.open()
        }
        
        try await Task.sleep(for: .milliseconds(500))
        
        // Then
        #expect(!landed.isOpen, "the write slipped past a fence another store was holding")
        
        release.open()
        
        try await writer.value
        try await holder.value
        
        #expect(landed.isOpen, "the write never acquired the fence")
    }
    
    // MARK: - Public
    // MARK: - Private
    /// Holds the brain's fence until released. It returns once the fence is held.
    private func holdFence(until release: Gate) async -> Task<Void, any Error> {
        let held = Gate()
        let store = home.store
        let holder = Task.detached {
            try await store.exclusive {
                held.open()
                
                await release.wait()
            }
        }
        
        await held.wait()
        
        return holder
    }
}
