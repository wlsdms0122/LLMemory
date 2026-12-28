//
//  NoteComposer.swift
//  LLMemory
//
//  Created by JSilver on 8/15/26.
//

import Foundation

/// Builds what a new or edited note is made of: the body a create_note lands
/// (scaffolded from its template frame when it declares one), and the custom
/// frontmatter fields an op carries that the note, not the op, is meant to keep.
struct NoteComposer {
    // MARK: - Property
    private let frontmatter = Frontmatter()
    
    private let template = Template()
    
    private let frames = TemplateFrames()
    
    // MARK: - Initializer
    // MARK: - Public
    func composeCreateBody(
        _ operation: OperationPayload,
        _ db: StoreTransaction,
        _ brain: BrainContext
    ) throws -> String {
        var content = trimmedEnd(operation["content"] as? String ?? "")
        let templateId = (operation["template"] as? String).flatMap { value in value.isEmpty ? nil : value }
        
        if let templateId, content.isEmpty,
            let frame = try frames.frame(db, brain, templateId: templateId) {
            content = template.scaffold(frame)
        }
        
        return wholeText(content)
    }
    
    /// The text of a note that is given whole: without the empty lines at its start, and with one line feed at its end.
    func wholeText(_ text: String) -> String {
        let scalars = trimmedEnd(text).unicodeScalars
        
        return String(scalars.drop(while: FrontmatterValue.lineEnds.contains)) + "\n"
    }
    
    /// A text less the spaces and line ends at its end.
    func trimmedEnd(_ text: String) -> String {
        let form = FrontmatterValue()
        var scalars = text.unicodeScalars[...]
        
        while let last = scalars.last, form.isSpace(last) || FrontmatterValue.lineEnds.contains(last) {
            scalars.removeLast()
        }
        
        return String(scalars)
    }
    
    /// The tags an operation gives, each as the tag its alias stands for.
    func canonicalTags(_ db: StoreTransaction, _ tags: [String]) throws -> [String] {
        try tags.map { tag in try CanonicalizeTagOperation(tag: FrontmatterValue().trimmed(tag)).execute(db) }
    }
    
    func mergeFields(_ document: inout FrontmatterDocument, _ fields: [String: Any]) throws {
        func string(_ key: String, _ value: Any) throws -> String {
            guard let string = value as? String else {
                throw FieldTypeError(field: key, expected: "string", got: value)
            }
            
            return string
        }
        
        func list(_ key: String, _ value: Any) throws -> [String] {
            guard let array = value as? [Any] else {
                throw FieldTypeError(field: key, expected: "list of strings", got: value)
            }
            
            guard array.count == array.compactMap({ element in element as? String }).count else {
                throw FieldTypeError(field: key, expected: "list of strings", got: value)
            }
            
            return array.compactMap { element in element as? String }
        }
        
        // A custom field is one `key: value` frontmatter line, so its value is a single text with no nesting.
        func scalar(_ key: String, _ value: Any) throws -> String {
            // A number has several spellings, and which one the field is to hold is for whoever gives it to say.
            guard let text = value as? String else {
                throw FieldTypeError(field: key, expected: "a string (write a number or a boolean as one)", got: value)
            }
            
            let trimmed = FrontmatterValue().trimmed(text)
            
            guard !trimmed.isEmpty else {
                throw FieldTypeError(field: key, expected: "a text with something in it (null removes the field)", got: value)
            }
            
            return trimmed
        }
        
        for (key, value) in fields {
            switch key {
            case "title":
                document.title = try string(key, value)
            
            case "summary":
                document.summary = try string(key, value)
            
            case "tags":
                document.tags = try list(key, value)
            
            case "priority":
                document.priority = try string(key, value)
            
            case "source":
                document.source = try frontmatter.decodeSource(value)
            
            case "promoted_from":
                let promotedFrom = try list(key, value)
                document.promotedFrom = promotedFrom.isEmpty ? nil : promotedFrom
            
            case "entities":
                let entities = try list(key, value)
                document.entities = entities.isEmpty ? nil : entities
            
            case "governs":
                let actions = try list(key, value).map(FrontmatterValue().trimmed)
                
                for action in actions where ActionName(action) == nil { throw NotesError.invalidAction(action) }
                
                document.governs = actions
            
            default:
                guard OperationVocabulary.frontmatterReserved.contains(key) == false else {
                    throw ReservedFieldError(field: key)
                }
                
                guard OperationVocabulary.extraKeyRegex.firstMatch(
                    in: key,
                    range: NSRange(location: 0, length: (key as NSString).length)
                ) != nil
                else {
                    throw FieldTypeError(
                        field: key,
                        expected: "a frontmatter key (letters a-z in either case, digits and _, no digit first)",
                        got: value
                    )
                }
                
                if value is NSNull {
                    document.extra.removeValue(forKey: key)
                } else {
                    document.extra[key] = try scalar(key, value)
                }
            }
        }
    }
    
    // MARK: - Private
}
