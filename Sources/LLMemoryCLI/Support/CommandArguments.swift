//
//  CommandArguments.swift
//  LLMemoryCLI
//
//  Created by JSilver on 12/25/26.
//

import ArgumentParser
import Foundation

/// What a call was given, in the order its command takes it. The options of every call mean the same said before the
/// command as after it, though only what comes after is parsed as the command's.
struct CommandArguments {
    // MARK: - Property
    private static let options = ["--home", "--session-id"]
    
    let values: [String]
    
    // MARK: - Initializer
    init(_ given: [String], of root: any ParsableCommand.Type) {
        // What comes after `--` is no option, whatever it looks like.
        let end = given.firstIndex(of: "--") ?? given.endIndex
        var rest = (given[..<end].flatMap(Self.split) + given[end...])[...]
        var leading: [String] = []
        
        while let argument = rest.first {
            if Self.options.contains(argument), rest.count > 1 {
                leading += rest.prefix(2)
                rest = rest.dropFirst(2)
            } else if Self.options.contains(where: { option in argument.hasPrefix(option + "=") }) {
                leading.append(argument)
                rest = rest.dropFirst()
            } else {
                break
            }
        }
        
        // Of an option given twice the last counts, so these go before any that the command was given itself.
        let command = rest.prefix { argument in !argument.hasPrefix("-") }
        
        var known = 0
        var named = root
        
        for word in command {
            guard let next = named.configuration.subcommands.first(where: { command in
                command.configuration.commandName == word || command.configuration.aliases.contains(word)
            })
            else {
                break
            }
            
            named = next
            known += 1
        }
        
        // A command that only groups others takes no option of every call, and would be refused for the option and not
        // for the word that names none of them.
        values = named.configuration.subcommands.isEmpty || known == command.count
            ? command + leading + rest.dropFirst(command.count)
            : Array(command)
    }
    
    // MARK: - Public
    // MARK: - Private
    /// The options of every call and what goes with them, given as one argument, which is what a shell that does not
    /// split a variable makes of one that holds them. No option has a space in its name.
    private static func split(_ argument: String) -> [String] {
        guard options.contains(where: { option in argument.hasPrefix(option + " ") }) else { return [argument] }
        
        let arguments = argument.split(separator: " ", omittingEmptySubsequences: false)
            .reduce(into: [String]()) { arguments, word in
                if let last = arguments.last, !last.hasPrefix("--"), !word.hasPrefix("--") {
                    // A value may hold spaces, as a path does.
                    arguments[arguments.count - 1] = "\(last) \(word)"
                } else if !word.isEmpty {
                    arguments.append(String(word))
                }
            }
        
        return arguments.map { argument in
            String(argument.reversed().drop { character in character == " " }.reversed())
        }
    }
}
