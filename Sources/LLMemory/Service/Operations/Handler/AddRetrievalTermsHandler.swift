//
//  AddRetrievalTermsHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct AddRetrievalTermsHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "attach LLM-emitted retrieval terms (alias/cue) to a note. They are inserted as status=pending, then promoted to active/rejected by llmemory's own round-trip + IDF validation pass (LLM never decides). 'alias' = synonym/abbreviation/the word in another language covering BM25 synonymy blind spots. A name is what people forget first, so give the everyday words somebody would say without it: what the thing is, what one does with it, what went wrong or was decided. Leave out words the title and summary have, and words that fit many other notes; 'cue' = a question this note would answer (write-time HyDE). Active terms are indexed into notes_fts.enrich and become searchable with no read-time cost.",
        fields: [
            .required("id", role: .noteId, "target note id"),
            .required("kind", role: .text, "'alias' | 'cue'"),
            .required("terms", "non-empty string list of alias phrases or cue questions (capped by config enrich.max_terms_per_op, default 12)"),
            .optional("provenance", role: .text, "producer id, e.g. 'session:claude-sonnet-5-6'; used for batch audit + purge_enrichment recall")
        ],
        example: ##"{"op":"add_retrieval_terms","id":"my-note","kind":"alias","terms":["find notes","retrieval synonym"],"provenance":"session:claude-sonnet-5-6"}"##
    )
    
    private let noteExistence = NoteExistence()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let noteId = operation["id"] as? String ?? ""
        
        if let rejection = try noteExistence.rejectionForUnknown(noteId, db: db) {
            return rejection
        }
        
        let kind = operation["kind"] as? String ?? ""
        
        if kind != "alias" && kind != "cue" {
            return "invalid kind: \(kind) (expected 'alias' or 'cue')"
        }
        
        guard let terms = operation["terms"] as? [Any], !terms.isEmpty else {
            return "terms must be non-empty list"
        }
        
        let phrases = terms
            .compactMap { term in term as? String }
            .filter { term in !term.trimmingCharacters(in: .whitespaces).isEmpty }
        
        if phrases.isEmpty { return "terms must contain at least one non-empty string" }
        
        let capacity = context.brain.config.getInt("enrich.max_terms_per_op", default: 12)
        
        if phrases.count > capacity {
            return "too many terms: \(phrases.count) (cap \(capacity), see config enrich.max_terms_per_op)"
        }
        
        return nil
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let noteId = try operation.text("id")
        let kind = try operation.text("kind")
        let provenance = (operation["provenance"] as? String)
            .flatMap { value in value.isEmpty ? nil : value }
        let terms = (operation["terms"] as? [Any])?
            .compactMap { term in term as? String }
            .map { term in term.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { term in !term.isEmpty } ?? []
        var inserted = 0
        
        for term in terms {
            inserted += try UpsertPendingTermOperation(
                noteId: noteId,
                kind: kind,
                term: term,
                provenance: provenance,
                now: now
            ).execute(db)
        }
        
        return [
            "status": "ok",
            "ids": [noteId],
            "note": "added \(inserted) \(kind) term(s) (pending validation)"
        ]
    }
    
    // MARK: - Private
}
