//
//  PayloadNumber.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Reads a number from a decoded JSON payload and refuses booleans. `JSONSerialization` decodes `true` to an
/// `NSNumber`, which `as? Double` reads as 1.0. The check compares the CoreFoundation type ID because `raw is Bool`
/// also matches an `NSNumber` holding 0 or 1, which would refuse those valid numbers.
struct PayloadNumber {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    func value(of raw: Any?) -> Double? {
        guard let raw, CFGetTypeID(raw as CFTypeRef) != CFBooleanGetTypeID() else {
            return nil
        }
        
        if let double = raw as? Double { return double }
        if let int = raw as? Int { return Double(int) }
        if let number = raw as? NSNumber { return number.doubleValue }
        
        return nil
    }
    
    // MARK: - Private
}
