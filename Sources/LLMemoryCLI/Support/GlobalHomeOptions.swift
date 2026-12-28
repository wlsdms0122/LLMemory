//
//  GlobalHomeOptions.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/7/26.
//

import ArgumentParser
import Foundation
import LLMemory

struct GlobalHomeOptions: ParsableArguments {
    // MARK: - Property
    @Option(
        name: .long,
        help: ArgumentHelp(
            "The brain's bundle, such as brain.llmemory.",
            discussion: """
                Required (e.g. `llmemory query stats --home brain.llmemory`).
                """,
            valueName: "bundle"
        )
    )
    var home: String = ""
    
    @Option(
        name: .long,
        help: ArgumentHelp(
            "The session this call belongs to, for the record of retrievals, links and reminders.",
            discussion: """
                Overrides MEMORY_SESSION_ID env. Stable across calls within \
                the same conversation/thread. Owner is normally the runtime \
                (ambient via env); use this flag for debug/override.
                """,
            valueName: "id"
        )
    )
    private var sessionId: String = ""
    
    /// The session this invocation belongs to. The flag wins over the MEMORY_SESSION_ID environment variable. Resolve
    /// it only here and pass the value down. A service that derived it again could get a different answer.
    var session: SessionId? {
        SessionId(sessionId) ?? SessionId(ProcessInfo.processInfo.environment["MEMORY_SESSION_ID"])
    }
    
    // MARK: - Initializer
    // MARK: - Public
    func validate() throws {
        if home.isEmpty {
            throw ValidationError("--home <bundle> required")
        }
    }
    
    // MARK: - Private
}
