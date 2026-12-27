//
//  CommandInput.swift
//  LLMemoryCLI
//
//  Created by JSilver on 8/15/26.
//

import Foundation
import LLMemory

/// Reads a command's payload from the argument if it is non-empty, and from stdin otherwise. An interactive terminal on
/// stdin is refused, because silently waiting for a human is worse than an error.
struct CommandInput {
    // MARK: - Property
    // MARK: - Initializer
    // MARK: - Public
    /// Returns the payload trimmed of surrounding whitespace. Returns nil, after writing the reason to stderr, when
    /// stdin is a terminal or the trimmed text is empty.
    func readInputText(_ raw: String?) -> String? {
        let text: String
        
        if let raw, !raw.isEmpty {
            text = raw
        } else {
            if isatty(fileno(stdin)) != 0 {
                FileHandle.standardError.write(
                    "no input; pass --input '<JSON>' or pipe JSON to stdin\n".data(using: .utf8)!
                )
                
                return nil
            }
            
            let data = FileHandle.standardInput.readDataToEndOfFile()
            text = String(data: data, encoding: .utf8) ?? ""
        }
        
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if trimmed.isEmpty {
            FileHandle.standardError.write(
                "empty input; pass --input '<JSON>' or pipe JSON to stdin\n".data(using: .utf8)!
            )
            
            return nil
        }
        
        return trimmed
    }
    
    func readJSON(_ raw: String?) throws -> [String: Any]? {
        guard let trimmed = readInputText(raw) else { return nil }
        
        return parseJSONObject(trimmed)
    }
    
    private func parseJSONObject(_ trimmed: String) -> [String: Any]? {
        guard let data = trimmed.data(using: .utf8) else {
            FileHandle.standardError.write("invalid encoding\n".data(using: .utf8)!)
            
            return nil
        }
        
        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: data)
        } catch {
            let detail = (error as NSError).userInfo[NSDebugDescriptionErrorKey] as? String
                ?? error.localizedDescription
            
            FileHandle.standardError.write("invalid JSON: \(detail)\n".data(using: .utf8)!)
            
            return nil
        }
        
        guard let dictionary = object as? [String: Any] else {
            FileHandle.standardError.write("JSON must be an object\n".data(using: .utf8)!)
            
            return nil
        }
        
        return dictionary
    }
    
    /// Returns the trimmed text itself, not a re-serialization, because the ops payload crosses the transaction
    /// boundary as a JSON string. The shape is still checked here in the CLI to keep the exit 2 contract.
    func readJSONText(_ raw: String?) throws -> String? {
        guard let trimmed = readInputText(raw) else { return nil }
        
        guard parseJSONObject(trimmed) != nil else { return nil }
        
        return trimmed
    }
    
    // MARK: - Private
}
