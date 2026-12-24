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
        summary: "propose an LLM semantic-association link (kind=assoc) between two notes. A proposal alone always weighs less than links.neighbor_floor, so retrieval does not follow it until the two notes are read together; one that nobody reads together fades and is forgotten. Proposing again renews it and adds nothing.",
        fields: [
            .required("src", role: .noteId, "source note id"),
            .required("dst", role: .noteId, "destination note id (must differ from src)"),
            .optional("kind", role: .text, "link kind — only 'assoc' is accepted; default 'assoc'"),
            .optional("provenance", role: .text, "producer id; used for batch audit + purge_enrichment recall"),
            .optional("confidence", "(0,1] LLM self-reported confidence; uncalibrated, so it only places the proposal between links.proposed_initial_weight and links.neighbor_floor, never at or above the floor. Default 1.0.")
        ],
        example: ##"{"op":"propose_link","src":"note-a","dst":"note-b","kind":"assoc","confidence":0.8,"provenance":"forge:capture:claude-sonnet-4-6"}"##
    )
    
    private let noteExistence = NoteExistence()
    private let number = PayloadNumber()
    
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let src = op["src"] as? String ?? ""
        let dst = op["dst"] as? String ?? ""
        
        if src == dst { return "src and dst must differ" }
        
        if let rawKind = op["kind"] {
            let kind = rawKind as? String ?? ""
            
            if kind != LinkKind.assoc.rawValue {
                return "invalid kind: \(kind) (propose_link only supports 'assoc')"
            }
        }
        
        if let rejection = try noteExistence.rejectionForUnknown(src, context: context, db: db) {
            return "src: \(rejection)"
        }
        
        if let rejection = try noteExistence.rejectionForUnknown(dst, context: context, db: db) {
            return "dst: \(rejection)"
        }
        
        if op["confidence"] != nil {
            guard let confidence = number.value(of: op["confidence"]),
                confidence > 0, confidence <= 1
            else {
                return "confidence must be a number in (0, 1]"
            }
        }
        
        return nil
    }
    
    func write(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let src = op["src"] as! String
        let dst = op["dst"] as! String
        let provenance = (op["provenance"] as? String)
            .flatMap { value in value.isEmpty ? nil : value }
        let confidence = number.value(of: op["confidence"]) ?? 1.0
        
        // validate() refused every other kind, so there is only this one left.
        guard let (source, destination) = LinkKind.assoc.endpoints(src: src, dst: dst) else {
            return ["status": "ok", "ids": [], "note": "skipped self-loop \(src)"]
        }
        
        let weight = try LinkWriter(plasticity: LinkPlasticity(context.brain.genes))
            .propose(db, src: source, dst: destination, confidence: confidence, provenance: provenance, at: now)
        
        return [
            "status": "ok",
            "ids": [source, destination],
            "note": "proposed \(LinkKind.assoc.rawValue) edge \(source)→\(destination) (weight \(String(format: "%.2f", weight)), dormant)"
        ]
    }
    
    // MARK: - Private
}
