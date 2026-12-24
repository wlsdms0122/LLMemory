//
//  Database.swift
//  SQLiteKit
//
//  Created by JSilver on 12/23/26.
//

import Foundation
import SQLite3

/// The handle a transaction lends to its body. It is valid only inside that body.
public final class Database {
    // MARK: - Property
    private static let busyTimeout: Int32 = 10_000
    
    /// SQLite copies a value bound with this destructor before the call returns.
    private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    
    private let handle: OpaquePointer
    
    /// Rows the last INSERT, UPDATE or DELETE touched.
    public var changesCount: Int {
        Int(sqlite3_changes(handle))
    }
    
    public var lastInsertedRowID: Int64 {
        sqlite3_last_insert_rowid(handle)
    }
    
    var isInsideTransaction: Bool {
        sqlite3_get_autocommit(handle) == 0
    }
    
    // MARK: - Initializer
    init(path: String) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOMUTEX
        let code = sqlite3_open_v2(path, &handle, flags, nil)
        
        guard let handle else {
            throw DatabaseError(code: code, message: "no memory for a connection")
        }
        
        guard code == SQLITE_OK else {
            let error = DatabaseError(code: code, message: String(cString: sqlite3_errmsg(handle)))
            sqlite3_close_v2(handle)
            
            throw error
        }
        
        sqlite3_extended_result_codes(handle, 1)
        sqlite3_busy_timeout(handle, Self.busyTimeout)
        
        self.handle = handle
    }
    
    // MARK: - Public
    /// Runs every statement in the text. The arguments fill the placeholders in the order they appear.
    public func execute(sql: String, arguments: Arguments = []) throws {
        var remaining = arguments.values[...]
        
        try sql.withCString { start in
            var next: UnsafePointer<CChar>? = start
            
            while let current = next, current.pointee != 0 {
                var statement: OpaquePointer?
                
                try check(sqlite3_prepare_v2(handle, current, -1, &statement, &next), sql: sql)
                
                // Trailing whitespace and comments compile to no statement.
                guard let statement else { continue }
                
                defer { sqlite3_finalize(statement) }
                
                remaining = try bind(remaining, to: statement, sql: sql)
                
                try step(statement, sql: sql) { _ in true }
            }
        }
        
        guard remaining.isEmpty else {
            throw DatabaseError(code: SQLITE_MISUSE, message: "wrong number of statement arguments", sql: sql)
        }
    }
    
    /// A boundary inside the open transaction that rolls back alone. The failure comes back as a value because the
    /// transaction around it goes on.
    public func savepoint<T>(_ body: () throws -> T) throws -> Result<T, any Error> {
        try execute(sql: "SAVEPOINT nested")
        
        do {
            let value = try body()
            try execute(sql: "RELEASE nested")
            
            return .success(value)
        } catch {
            guard isInsideTransaction else { throw error }
            
            try execute(sql: "ROLLBACK TO nested")
            try execute(sql: "RELEASE nested")
            
            return .failure(error)
        }
    }
    
    // MARK: - Private
    func fetch(sql: String, arguments: Arguments, limit: Int? = nil) throws -> [Row] {
        var statement: OpaquePointer?
        
        try check(sqlite3_prepare_v2(handle, sql, -1, &statement, nil), sql: sql)
        
        guard let statement else {
            throw DatabaseError(code: SQLITE_MISUSE, message: "not a statement", sql: sql)
        }
        
        defer { sqlite3_finalize(statement) }
        
        guard try bind(arguments.values[...], to: statement, sql: sql).isEmpty else {
            throw DatabaseError(code: SQLITE_MISUSE, message: "wrong number of statement arguments", sql: sql)
        }
        
        let columnCount = sqlite3_column_count(statement)
        let columns = (0..<columnCount).map { index in String(cString: sqlite3_column_name(statement, index)) }
        var rows: [Row] = []
        
        try step(statement, sql: sql) { statement in
            rows.append(Row(
                columns: columns,
                values: (0..<columnCount).map { index in value(at: index, in: statement) }
            ))
            
            return limit.map { limit in rows.count < limit } ?? true
        }
        
        return rows
    }
    
    private func step(
        _ statement: OpaquePointer,
        sql: String,
        _ next: (OpaquePointer) -> Bool
    ) throws {
        while true {
            let code = sqlite3_step(statement)
            
            switch code {
            case SQLITE_ROW:
                guard next(statement) else { return }
                
            case SQLITE_DONE:
                return
                
            default:
                throw error(code, sql: sql)
            }
        }
    }
    
    /// Fills the statement's placeholders from the front and returns the values left over.
    private func bind(
        _ values: ArraySlice<Value>,
        to statement: OpaquePointer,
        sql: String
    ) throws -> ArraySlice<Value> {
        let count = Int(sqlite3_bind_parameter_count(statement))
        
        guard values.count >= count else {
            throw DatabaseError(code: SQLITE_MISUSE, message: "wrong number of statement arguments", sql: sql)
        }
        
        for (offset, value) in values.prefix(count).enumerated() {
            try check(bind(value, at: Int32(offset + 1), in: statement), sql: sql)
        }
        
        return values.dropFirst(count)
    }
    
    private func bind(_ value: Value, at index: Int32, in statement: OpaquePointer) -> Int32 {
        switch value {
        case .null:
            return sqlite3_bind_null(statement, index)
            
        case let .integer(number):
            return sqlite3_bind_int64(statement, index, number)
            
        case let .real(number):
            return sqlite3_bind_double(statement, index, number)
            
        case let .text(text):
            var text = text
            
            return text.withUTF8 { buffer in
                // SQLite reads a null address as NULL, and an empty buffer may have none.
                guard let start = buffer.baseAddress, !buffer.isEmpty else {
                    return sqlite3_bind_text(statement, index, "", 0, Self.transient)
                }
                
                return start.withMemoryRebound(to: CChar.self, capacity: buffer.count) { start in
                    sqlite3_bind_text64(
                        statement,
                        index,
                        start,
                        UInt64(buffer.count),
                        Self.transient,
                        UInt8(SQLITE_UTF8)
                    )
                }
            }
            
        case let .blob(data):
            guard !data.isEmpty else { return sqlite3_bind_zeroblob(statement, index, 0) }
            
            return data.withUnsafeBytes { buffer in
                sqlite3_bind_blob64(statement, index, buffer.baseAddress, UInt64(buffer.count), Self.transient)
            }
        }
    }
    
    private func value(at index: Int32, in statement: OpaquePointer) -> Value {
        switch sqlite3_column_type(statement, index) {
        case SQLITE_INTEGER:
            return .integer(sqlite3_column_int64(statement, index))
            
        case SQLITE_FLOAT:
            return .real(sqlite3_column_double(statement, index))
            
        case SQLITE_TEXT:
            guard let start = sqlite3_column_text(statement, index) else { return .text("") }
            
            let count = Int(sqlite3_column_bytes(statement, index))
            
            return .text(String(decoding: UnsafeBufferPointer(start: start, count: count), as: UTF8.self))
            
        case SQLITE_BLOB:
            guard let start = sqlite3_column_blob(statement, index) else { return .blob(Data()) }
            
            return .blob(Data(bytes: start, count: Int(sqlite3_column_bytes(statement, index))))
            
        default:
            return .null
        }
    }
    
    private func check(_ code: Int32, sql: String) throws {
        guard code == SQLITE_OK else { throw error(code, sql: sql) }
    }
    
    private func error(_ code: Int32, sql: String) -> DatabaseError {
        DatabaseError(code: code, message: String(cString: sqlite3_errmsg(handle)), sql: sql)
    }
    
    deinit {
        sqlite3_close_v2(handle)
    }
}
