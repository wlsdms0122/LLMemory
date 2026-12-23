//
//  String+Extension.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

import Foundation

extension String {
    func unicodeScalarPrefix(_ count: Int) -> String {
        let scalars = unicodeScalars.prefix(count)
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        
        return String(view)
    }
    
    /// The lines of a text, parted at each line feed, and at each carriage return with the line feed after it. The end
    /// of the last line starts no other.
    func textLines() -> [String] {
        var lines = [""]
        var previous: Unicode.Scalar?
        
        for scalar in unicodeScalars {
            switch scalar {
            case "\n" where previous == "\r": break
            case "\n", "\r": lines.append("")
            default: lines[lines.count - 1].unicodeScalars.append(scalar)
            }
            
            previous = scalar
        }
        
        if lines.last?.isEmpty == true { lines.removeLast() }
        
        return lines
    }
    
    func trimmingTrailingNewlines() -> String {
        var string = self
        
        while string.hasSuffix("\n") {
            string.removeLast()
        }
        
        return string
    }
}

func intListLiteral(_ values: [Int]) -> String {
    "[" + values.map(String.init).joined(separator: ", ") + "]"
}
