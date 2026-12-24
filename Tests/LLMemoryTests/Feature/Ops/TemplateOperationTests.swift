//
//  TemplateOperationTests.swift
//  LLMemoryTests
//
//  Created by JSilver on 12/24/26.
//

import SQLite
import Testing
@testable import LLMemory

@Suite("TemplateOperation Tests", .serialized)
struct TemplateOperationTests {
    // MARK: - Property
    private let home: MemoryHome
    
    // MARK: - Initializer
    init() async throws {
        home = try await MemoryHome()
    }
    
    // MARK: - Test
    @Test("a note made with a template and no content gets the template's headings")
    func createScaffoldsTheFrame() throws {
        // Given
        createTemplate()
        
        // When
        let result = createDocument()
        
        // Then
        #expect(result.status == "ok", "\(result.error)")
        #expect(try home.bodyText(of: "document").contains("# Plan\n\n## Steps\n\n# Notes"))
        #expect(try home.read { database in
            try String.fetchOne(database, sql: "SELECT template FROM notes WHERE id = 'document'")
        } == "template")
    }
    
    @Test("a template that is not there is refused")
    func createRefusesAnUnknownTemplate() {
        // When
        let result = createDocument(content: "# Plan\nx\n")
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("unknown template"))
    }
    
    @Test("a note made with a section outside the frame is not kept")
    func createKeepsToTheFrame() throws {
        // Given
        createTemplate()
        
        // When
        let result = createDocument(content: "# Plan\n## Steps\n# Extra\n# Notes\n")
        
        // Then
        #expect(result.status == "failed")
        #expect(result.error.contains("template frame"))
        #expect(try !exists("document"))
    }
    
    @Test("an edit that stays in the frame is kept, and one that leaves it is not")
    func editKeepsToTheFrame() throws {
        // Given
        createTemplate()
        createDocument()
        
        // When
        let inside = home.apply([
            "op": "patch_section", "id": "document", "section": "# Plan > ## Steps", "action": "append", "content": "- first"
        ])
        let outside = home.apply([
            "op": "patch_section", "id": "document", "section": "# Plan > ## Steps", "action": "remove"
        ])
        
        // Then
        #expect(inside.status == "ok", "\(inside.error)")
        #expect(outside.status == "failed")
        #expect(outside.error.contains("template frame"))
        #expect(try home.bodyText(of: "document").contains("## Steps\n\n- first"))
    }
    
    @Test("an edit of a template that its documents do not follow is not kept")
    func editOfATemplateChecksItsDocuments() throws {
        // Given
        createTemplate(isLocked: false)
        createDocument()
        
        // When
        let result = home.apply([
            "op": "patch_section", "id": "template", "section": "# Notes", "action": "append", "content": "# Extra\nx"
        ])
        
        // Then
        #expect(result.status == "failed")
        #expect(result.error.contains("template frame"))
        #expect(try !home.bodyText(of: "template").contains("Extra"))
    }
    
    @Test("a document that left its frame can still be deleted")
    func deleteAsksNoFrame() throws {
        // Given
        createTemplate()
        createDocument()
        
        try home.overwriteBody(of: "template", with: "# Another\n")
        try home.reindexNote(id: "template")
        
        // When
        let edited = home.apply(["op": "set_frontmatter", "id": "document", "fields": ["summary": "changed"]])
        let deleted = home.apply(["op": "delete_note", "id": "document", "reason": "test"])
        
        // Then
        #expect(edited.error.contains("template frame"), "\(edited.error)")
        #expect(deleted.status == "ok", "\(deleted.error)")
        #expect(try !exists("document"))
    }
    
    @Test("a locked note is not changed by an operation")
    func lockedNoteIsNotChanged() {
        // Given
        createTemplate()
        
        // When
        let result = home.apply([
            "op": "patch_section", "id": "template", "section": "# Notes", "action": "append", "content": "x"
        ])
        
        // Then
        #expect(result.status == "rejected")
        #expect(result.error.contains("locked"))
    }
    
    @Test("a note with a template and a locked note are left out of the clusters")
    func clustersLeaveOutWhatIsNotToBeJoined() throws {
        // Given
        createTemplate()
        
        for id in ["first", "second"] { home.createNote(id: id, fields: ["entities": ["Keeper"]]) }
        
        createDocument(fields: ["entities": ["Keeper"]])
        home.createNote(id: "locked", fields: ["entities": ["Keeper"], "locked": true])
        
        // When
        let clusters = try home.readScope { db in try home.candidateDetector.clusters(db) }
        
        // Then
        #expect(clusters.map { cluster in Set(cluster.members.map(\.id)) } == [["first", "second"]])
    }
    
    @Test("a template is read as its headings, each with its guide")
    func readsAsAFrame() throws {
        // Given
        createTemplate()
        
        // When
        let (note, frame, _) = try home.readScope { db in
            try home.notesService.template(db, id: "template", sessionId: nil)
        }
        
        // Then
        #expect(note.id == "template")
        #expect(frame.map(\.title) == ["Plan", "Notes"])
        #expect(frame.map(\.guide) == ["How it is done.", "The rest."])
    }
    
    // MARK: - Private
    @discardableResult
    private func createTemplate(isLocked: Bool = true) -> OperationsResult {
        home.createNote(
            id: "template",
            content: "# Plan\nHow it is done.\n## Steps\nOne line each.\n# Notes\nThe rest.\n",
            fields: ["locked": isLocked]
        )
    }
    
    @discardableResult
    private func createDocument(content: String = "", fields: [String: Any] = [:]) -> OperationsResult {
        home.createNote(
            id: "document",
            content: content,
            fields: fields.merging(["template": "template"]) { _, template in template }
        )
    }
    
    private func exists(_ id: String) throws -> Bool {
        try home.read { database in try NoteExistsOperation(nid: id).execute(database) }
    }
}
