//
//  HandlerContext.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

public struct HandlerContext {
    // MARK: - Property
    /// Resolved once at the apply or dry-run entry. Handlers read it from here and do not derive it again from process
    /// globals.
    public let now: Int
    
    /// The brain this batch runs against, including where its files live and its configuration. Handlers take it from
    /// here, not from the scope they write through. A scope is only a database handle.
    let brain: BrainContext
    
    // MARK: - Initializer
    init(now: Int, brain: BrainContext) {
        self.now = now
        self.brain = brain
    }
    
    // MARK: - Public
    // MARK: - Private
}
