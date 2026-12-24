//
//  String+Line.swift
//  LLMemory
//
//  Created by JSilver on 8/7/26.
//

extension String {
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
