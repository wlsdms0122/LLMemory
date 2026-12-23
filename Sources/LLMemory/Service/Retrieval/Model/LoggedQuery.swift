//
//  LoggedQuery.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

/// A query from the log, with what it takes to run it again.
struct LoggedQuery {
    enum Replay {
        case search(tags: [String], limit: Int)
        case related
        
        var command: RetrievalCommand {
            switch self {
            case .search: .search
            case .related: .related
            }
        }
    }
    
    // MARK: - Property
    let id: Int
    let ts: Int
    let replay: Replay
    let text: String
    let sessionId: SessionId?
    
    // MARK: - Initializer
    /// Nothing for a command that logs no text to run it with, or one this build does not know.
    init?(_ event: RetrievalEvent) {
        let text: String?
        
        switch event.command.flatMap(RetrievalCommand.init) {
        case .search:
            replay = .search(
                tags: event.fields["tags"]?.strings ?? [],
                limit: event.fields["limit"]?.integer ?? 5
            )
            text = event.fields["query"]?.string
            
        case .related:
            replay = .related
            text = event.fields["text"]?.string
            
        case .neighbors, .get, nil:
            return nil
        }
        
        guard let text, !text.isEmpty else { return nil }
        
        id = event.id
        ts = event.ts
        self.text = text
        sessionId = event.sessionId
    }
    
    // MARK: - Public
    // MARK: - Private
}
