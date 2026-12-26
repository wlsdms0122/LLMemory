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
        + "recorded in genome_events with provenance. Pass value=null to reset to wild-type.",
        fields: [
            .required("gene", role: .text, "gene id from `genome list`"),
            .optional("value", "new numeric value within the gene's bounds; null/absent resets to wild-type"),
            .optional("reason", role: .text, "why — recorded as event detail")
        ],
        example: ##"{"op":"set_gene","gene":"links.sibling_rank_weight","value":0.2,"reason":"siblings crowd the answers"}"##
    )
    
    private let number = PayloadNumber()
    
    // MARK: - Initializer
    // MARK: - Public
    func validate(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> String? {
        let id = op["gene"] as? String ?? ""
        var value: Double?
        
        if let raw = op["value"], !(raw is NSNull) {
            guard let parsed = number.value(of: raw) else { return "value must be numeric" }
            
            value = parsed
        }
        
        return Genes.rejection(id, value: value).map { rejection in rejection.description }
    }
    
    func write(
        _ op: [String: Any],
        _ context: HandlerContext,
        _ db: StoreTransaction
    ) throws -> [String: Any] {
        let now = context.now
        let writer = GenomeWriter(config: context.brain.config)
        let id = op["gene"] as! String
        let reason = op["reason"] as? String
        
        // What went by went by under the value that is replaced, which an operation before this one may have set.
        let brain = try context.brain.asWritten(db)
        
        try LinkWriter(plasticity: LinkPlasticity(brain.genes)).settle(db, at: now)
        try ReadingLedger(brain).settle(db, at: now)
        try ActivityWindowTracker(windowGapSec: ActivationTuning(brain).windowGapSec).seal(db, now: now)
        _ = try LinkLearner(brain).removePastWindows(db, now: now)
        
        let note: String
        
        if let raw = op["value"], !(raw is NSNull), let value = number.value(of: raw) {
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
        
        // A shorter gap closes windows, and they give their evidence before what the request changes next.
        try LinkLearner(context.brain.asWritten(db)).learn(db, now: now)
        
        return ["status": "ok", "ids": [id], "note": note]
    }
    
    // MARK: - Private
    
}
