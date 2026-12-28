//
//  IntegrityLevel.swift
//  LLMemory
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// How deep a verification goes. Each level carries the ones below it.
public enum IntegrityLevel: Int, CaseIterable, Sendable {
    case l0 = 0
    case l1 = 1
    case l2 = 2
    case l3 = 3
    case l4 = 4
}
