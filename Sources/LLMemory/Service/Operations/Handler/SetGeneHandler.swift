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
        summary: "set a gene's per-brain value directly. Works on every cataloged gene (locked "
        + "write-path genes included; the lock only bars the homeostasis loop). Bounds-checked; "
        + "recorded in genome_events with provenance. Pass value=null to reset to wild-type.",
        fields: [
            .required("gene", role: .text, "gene id from `genome list`"),
            .optional("value", "new numeric value within the gene's bounds; null/absent resets to wild-type"),
            .optional("reason", role: .text, "why — recorded as event detail")
        ],
        example: ##"{"op":"set_gene","gene":"links.sibling_rank_weight","value":0.2,"reason":"형제 도배 실측 완화"}"##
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
        
        // The brain still reads the committed values here, which are the ones being replaced.
        try LinkWriter(plasticity: LinkPlasticity(context.brain.genes)).settle(db, at: now)
        try ReadingLedger(context.brain).settle(db, at: now)
        try ActivityWindowDeriver(windowGapSec: ActivationTuning(context.brain).windowGapSec).seal(db, now: now)
        
        if let raw = op["value"], !(raw is NSNull), let value = number.value(of: raw) {
            let result = try writer.set(
                db,
                geneId: id,
                value: value,
                cause: "set_gene",
                detail: reason,
                ts: now
            )
            
            return [
                "status": "ok",
                "ids": [id],
                "note": "gene \(id): \(result.old) → \(result.new)"
            ]
        }
        
        let old = try writer.reset(
            db,
            geneId: id,
            cause: "set_gene",
            ts: now
        )
        
        return ["status": "ok", "ids": [id], "note": "gene \(id): \(old) → wild-type"]
    }
    
    // MARK: - Private
    
}
