//
//  ReminderEvent.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// That notes were given for the actions of a request, as its event records it.
struct ReminderEvent {
    // MARK: - Property
    let actions: [String]
    let noteIds: [String]
    
    var payload: EventPayload {
        EventPayload(["actions": JSONValue(actions), "note_ids": JSONValue(noteIds)])
    }
    
    // MARK: - Initializer
    init(actions: [String], noteIds: [String]) {
        self.actions = actions
        self.noteIds = noteIds
    }
    
    /// A payload that does not parse gave nothing.
    init?(_ row: EventRow) {
        guard let fields = try? JSONDecoder().decode([String: JSONValue].self, from: Data(row.payload.utf8)),
            let noteIds = fields["note_ids"]?.strings
        else {
            return nil
        }
        
        self.init(actions: fields["actions"]?.strings ?? [], noteIds: noteIds)
    }
    
    // MARK: - Public
    // MARK: - Private
}
