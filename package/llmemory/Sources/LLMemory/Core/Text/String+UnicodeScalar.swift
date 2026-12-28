//
//  String+UnicodeScalar.swift
//  LLMemory
//
//  Created by JSilver on 12/25/26.
//

extension String {
    func unicodeScalarPrefix(_ count: Int) -> String {
        let scalars = unicodeScalars.prefix(count)
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        
        return String(view)
    }
}
