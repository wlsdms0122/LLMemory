//
//  SetGeneHandler.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

struct SetGeneHandler: OperationHandling {
    // MARK: - Property
    let schema = OperationSchema(
        summary: "set a gene's per-brain value directly. Works on every cataloged gene. Bounds-checked; "
        + "recorded in genome_events with provenance. Pass value=null to reset to wild-type. "
        + "Setting the value it already has leaves what was learned as it is.",
        fields: [
            .required("gene", role: .text, "gene id from `genome list`"),
            .optional("value", "new numeric value within the gene's bounds; null/absent resets to wild-type"),
            .optional("reason", role: .text, "why (recorded as event detail)")
        ],
        example: ##"{"op":"set_gene","gene":"links.sibling_rank_weight","value":0.2,"reason":"siblings crowd the answers"}"##
    )
    
    private let number = PayloadNumber()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let id = operation["gene"] as? String ?? ""
        var value: Double?
        
        if let raw = operation["value"], !(raw is NSNull) {
            guard let parsed = number.value(of: raw) else { return "value must be numeric" }
            
            value = parsed
        }
        
        return Genes.rejection(id, value: value).map { rejection in rejection.description }
    }
    
    func write(
        _ operation: OperationPayload,
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let writer = GenomeWriter(config: context.brain.config)
        let id = try operation.text("gene")
        let reason = operation["reason"] as? String
        
        // An operation before this one may have set the gene too.
        let before = try context.brain.asWritten(db)
        let note: String
        
        if let raw = operation["value"], !(raw is NSNull), let value = number.value(of: raw) {
            let result = try writer.set(
                db,
                geneId: id,
                value: value,
                cause: "set_gene",
                detail: reason,
                at: now
            )
            
            note = "gene \(id): \(result.old) → \(result.new)"
        } else {
            let old = try writer.reset(
                db,
                geneId: id,
                cause: "set_gene",
                at: now
            )
            
            note = "gene \(id): \(old) → wild-type"
        }
        
        let after = try context.brain.asWritten(db)
        
        if before.genes.double(id) != after.genes.double(id) {
            // What went by went by under the value that is replaced.
            try LinkWriter(plasticity: LinkPlasticity(before.genes)).settle(db, at: now)
            try ReadingLedger(before).settle(db, at: now)
            try ActivityWindowTracker(windowGapSeconds: ActivationTuning(before).windowGapSeconds).seal(db, now: now)
            _ = try LinkLearner(before).removePastWindows(db, now: now)
            // A shorter gap closes windows, and they give their evidence before what the request changes next.
            try LinkLearner(after).learn(db, now: now)
        }
        
        return ["status": "ok", "ids": [id], "note": note]
    }
    
    // MARK: - Private
    
}
