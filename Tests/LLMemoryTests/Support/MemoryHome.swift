//
//  MemoryHome.swift
//  LLMemoryTests
//
//  Created by JSilver on 8/8/26.
//

import Foundation
import SQLite
@testable import LLMemory

/// A brain of its own in a temporary folder, which goes with the test.
final class MemoryHome: BrainHome, @unchecked Sendable {
    // MARK: - Property
    let url: URL
    let now: Int
    let session: Session

    var layout: BrainLayout { session.context.layout }

    var genes: Genes { session.context.genes }

    var config: Config { session.context.config }

    func bootstrapScope() throws -> BootstrapScope {
        BootstrapScope(connection: StoreConnection(try session.store.driver.connect()), context: session.context)
    }

    // MARK: - Initializer
    init() async throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("llmemory-test-\(UUID().uuidString)")
        now = Int(Date().timeIntervalSince1970)

        let fileManager = FileManager.default

        try fileManager.createDirectory(
            at: url.appendingPathComponent("data"),
            withIntermediateDirectories: true
        )
        try fileManager.createDirectory(
            at: url.appendingPathComponent("cortex"),
            withIntermediateDirectories: true
        )

        session = try await Session.open(home: url.path)

        try await session.bootstrap()
    }

    deinit {
        try? FileManager.default.removeItem(at: url)

        session.store.driver.disconnect()
    }

    // MARK: - Public
    // MARK: - Private
}
