//
//  RetrievalTuning+Genes.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

// The operations take these numbers, so `RetrievalTuning` belongs to the module. Reading a brain's genome is the
// service's job, so the initializer that takes `Genes` lives here.
extension RetrievalTuning {
    // MARK: - Initializer
    init(_ genes: Genes) {
        self.init(
            similarLimit: genes.int("related.similar_limit"),
            expandHops: genes.int("related.expand_hops"),
            plasticity: LinkPlasticity(genes),
            siblingDiscount: genes.double("links.sibling_rank_weight")
        )
    }
}
