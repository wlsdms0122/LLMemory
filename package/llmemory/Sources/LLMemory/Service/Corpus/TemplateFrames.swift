//
//  TemplateFrames.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

/// The heading frame a template note declares. The database locates the note and its file holds the frame. This sits
/// above both so that no database operation has to open a file.
struct TemplateFrames {
    // MARK: - Property
    private let template = Template()
    private let noteFile = NoteFile()
    
    // MARK: - Initializer
    // MARK: - Public
    /// Returns nil when no such template note exists. A note that exists but cannot be read throws. Treating it as
    /// frameless would let notes that follow it drift unreported.
    func frame(
        _ db: StoreTransaction,
        _ brain: BrainContext,
        templateId: String
    ) throws -> [TemplateFrameNode]? {
        guard let file = try brain.notePath(db, templateId) else { return nil }
        
        return template.parseFrame(try noteFile.requireNote(at: file).body)
    }
    
    // MARK: - Private
}
