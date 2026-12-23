//
//  RetrievalTuning.swift
//  LLMemory
//
//  Created by JSilver on 8/17/26.
//

import Foundation

// How far and how hard retrieval reaches, resolved from one brain's genes.
//
// Every gene the read path is tuned by is named here once. The operations
// take the numbers — how wide to expand is a judgement about association, not
// something a row reader decides — and the genome shadow replay builds this
// from a brain with one gene swapped, so a replay says which values it ran
// with instead of the query re-deriving them mid-flight.
struct RetrievalTuning: Sendable {
    // MARK: - Property
    // How many FTS hits seed an associative snapshot.
    let similarLimit: Int

    // How many link hops the snapshot expands through.
    let expandHops: Int

    let plasticity: LinkPlasticity

    // How much a sibling link is discounted against a deliberate one.
    let siblingDiscount: Double

    // How long a question stays the one before the next.
    let primingWindowSec: Int

    // What a stem of the question before counts for against one of this.
    let primingWeight: Double

    // MARK: - Initializer
    init(
        similarLimit: Int,
        expandHops: Int,
        plasticity: LinkPlasticity,
        siblingDiscount: Double,
        primingWindowSec: Int,
        primingWeight: Double
    ) {
        self.similarLimit = similarLimit
        self.expandHops = expandHops
        self.plasticity = plasticity
        self.siblingDiscount = siblingDiscount
        self.primingWindowSec = primingWindowSec
        self.primingWeight = primingWeight
    }

    // MARK: - Public
    // MARK: - Private
}
