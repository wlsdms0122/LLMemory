//
//  Value.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

import Foundation

/// The five storage classes SQLite keeps a value in.
public enum Value: Equatable, Sendable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)
}
