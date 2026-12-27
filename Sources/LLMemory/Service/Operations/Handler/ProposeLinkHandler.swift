//
//  ProposeLinkHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct ProposeLinkHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "propose an LLM semantic-association link (kind=assoc) between two notes. It counts as reading the two together once, times `confidence`: retrieval follows it at once, by default for about two weeks at confidence 1, and longer only as the two are read together. In an answer it takes the place of another linked note, so propose a pair when work on the one needs the other. Proposing again renews it and adds nothing.",
        fields: [
            .required("src", role: .noteId, "source note id"),
            .required("dst", role: .noteId, "destination note id (must differ from src)"),
            .optional("kind", role: .text, "link kind: only 'assoc' is accepted; default 'assoc'"),
            .optional("provenance", role: .text, "producer id; used for batch audit + purge_enrichment recall"),
            .optional("confidence", "(0,1] how sure you are that work on the one needs the other. By default a link proposed with less than about 0.23 is not followed until the two are read together. Default 1.0.")
        ],
        example: ##"{"op":"propose_link","src":"note-a","dst":"note-b","kind":"assoc","confidence":0.8,"provenance":"session:claude-sonnet-5-6"}"##
    )
    
    private let noteExistence = NoteExistence()
    private let number = PayloadNumber()
    
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let source = operation["src"] as? String ?? ""
        let destination = operation["dst"] as? String ?? ""
        
        if source == destination { return "src and dst must differ" }
        
        if let rawKind = operation["kind"] {
            let kind = rawKind as? String ?? ""
            
            if kind != LinkKind.association.rawValue {
                return "invalid kind: \(kind) (propose_link only supports 'assoc')"
            }
        }
        
        if let rejection = try noteExistence.rejectionForUnknown(source, db: db) {
            return "src: \(rejection)"
        }
        
        if let rejection = try noteExistence.rejectionForUnknown(destination, db: db) {
            return "dst: \(rejection)"
        }
        
        if operation["confidence"] != nil {
            guard let confidence = number.value(of: operation["confidence"]),
                confidence > 0, confidence <= 1
            else {
                return "confidence must be a number in (0, 1]"
            }
        }
        
        return nil
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let source = try operation.text("src")
        let destination = try operation.text("dst")
        let provenance = (operation["provenance"] as? String)
            .flatMap { value in value.isEmpty ? nil : value }
        let confidence = number.value(of: operation["confidence"]) ?? 1.0
        
        // validate() refused every other kind, so there is only this one left.
        guard let (first, second) = LinkKind.association.endpoints(source: source, destination: destination) else {
            return ["status": "ok", "ids": [], "note": "skipped self-loop \(source)"]
        }
        
        let weight = try LinkWriter(plasticity: LinkPlasticity(context.brain.genes))
            .propose(db, source: first, destination: second, confidence: confidence, provenance: provenance, at: now)
        
        return [
            "status": "ok",
            "ids": [first, second],
            "note": "proposed \(LinkKind.association.rawValue) edge \(first)→\(second) (weight \(String(format: "%.2f", weight)))"
        ]
    }
    
    // MARK: - Private
}
