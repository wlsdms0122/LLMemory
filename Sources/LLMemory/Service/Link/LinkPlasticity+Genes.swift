//
//  LinkPlasticity+Genes.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

extension LinkPlasticity {
    // MARK: - Property
    // MARK: - Initializer
    init(_ genes: Genes) {
        self.init(
            halfLifeDays: genes.double("links.half_life_days"),
            readGain: genes.double("links.read_gain"),
            neighborFloor: genes.double("links.neighbor_floor"),
            proposedInitialWeight: genes.double("links.proposed_initial_weight"),
            forgetFloor: genes.double("links.forget_floor")
        )
    }
    
    // MARK: - Public
    // MARK: - Private
}
