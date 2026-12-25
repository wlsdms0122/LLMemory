//
//  ReadingForm.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

/// How much of a note was asked for when it was opened.
public enum ReadingForm: String, Encodable, Sendable {
    case whole
    case parts
    case budget
    case contents
    case frame
}
