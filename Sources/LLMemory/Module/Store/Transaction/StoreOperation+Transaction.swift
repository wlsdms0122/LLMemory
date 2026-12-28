//
//  StoreOperation+Transaction.swift
//  LLMemory
//
//  Created by JSilver on 12/28/26.
//

extension StoreOperation {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    @discardableResult
    func execute(_ transaction: StoreTransaction) throws -> Result {
        try transaction.run(self)
    }
    
    // MARK: - Private
}
