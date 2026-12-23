# LLMEMORY-5: Notes and their files

Status: draft

## Summary

A note is a file, and what the note says is worked out from the file and from nothing else. This spec decides which files are notes, what a file says for whatever it holds, when files are read, and how an operation writes one so that it reads back as what was meant. No file is refused for how it is written: what is not of its form says nothing, and is reported by its line.

## Motivation

Every rule about notes begins from what a note says, and [the principle](../README.md#what-llmemory-is) is that its file says it. People edit the files by hand, so a file can hold anything. Two people doing the work would part at the first file that is not as an operation writes it. One would refuse the file and go on with what it said before, so that what a note says depends on which of its versions happened to be read, and two brains with the same files answer differently. Another would refuse to read any file until this one is mended.

Its users cannot settle this from outside. They see the answers and not that a note has been answering from a text that is no longer there.

An operation is refused when it is not of its form, because whoever gave it is there to give it again. When a file is read, whoever wrote it may be long gone, and refusing it keeps from everyone else what the rest of the file says plainly.

The other way round has the same need. What an operation gives becomes lines of a file. A title of two lines, written as it was given, is a title and then whatever the second line says, such as that the note is locked.

## Rules

### Which files are notes

A note's file is at its place, a path from the brain's home:

```
place = "cortex/" part *( "/" part ) ".md"
part  = ( letter / digit ) *( letter / digit / "-" )
letter = "a" to "z"
digit  = "0" to "9"
```

The note's [id](../LLMEMORY-1/SPEC.md#what-a-note-has) is its parts joined by `.`: `cortex/a/b/c.md` is the file of `a.b.c`. So each place is that of one id, and each id has one place.

| What is under `cortex/` | What it is |
|---|---|
| a file at a place | that note's file, whatever it holds |
| another file whose name ends with `.md` | no note, and reported as a stray by its path |
| anything in `cortex/.trash/` or `cortex/.archive/`, and a file with any other name | no note, and nothing is said of it |

A symbolic link to a file is a file that holds what that file holds. A symbolic link to a folder is not entered.

**Note.** No name is set aside. `cortex/readme.md` is the note `readme`, and `cortex/README.md` is a stray, since no id has a capital letter.

### What a file holds

A file is taken as UTF-8. Bytes that are not are taken as U+FFFD, one for each longest beginning of a character that is there and one for each other byte. U+FEFF at the very start is dropped, and a carriage return is a line feed, together with the line feed after it when there is one. A line ends at a line feed and at nothing else.

A file whose first line is `---` and that has another such line has front matter: the lines between the first of them and the next. The note's text is everything after the second. In any other file there is no front matter, and the text is everything. Empty lines at the start of the text are dropped.

A line of the front matter is a field:

```
field = key ":" value
key   = ( ALPHA / "_" ) *( ALPHA / digit / "_" )
ALPHA = letter / "A" to "Z"
value = any characters
space = a tab, or a character of the Unicode category Zs
```

The spaces at the two ends of a value are no part of it. A field whose value is empty says nothing, and neither does a line of nothing but spaces.

What a field says is by its key:

| Key | Form of the value | A note without it |
|---|---|---|
| `title` | any | has the empty title |
| `priority` | `eager` or `lazy` | is `lazy` |
| `tags` | a list | has no tags |
| `summary` | any | has the empty summary |
| `entities` | a list | names none |
| `promoted_from` | a list | names none |
| `governs` | a list, each item [an action](../LLMEMORY-4/SPEC.md#what-a-note-governs) | governs none |
| `source` | a JSON array of texts, none of them empty, when it begins with `[`, and otherwise any, which is one source | has no source |
| `template` | an id | follows none |
| `seed`, `locked`, `stale` | `true` or `false` | is not |
| `invalidated_at`, `trashed_at` | a whole number from 1 to 2^63 - 1, in digits | has no such time, in seconds since 1970 |
| `invalidated_reason`, `trashed_reason` | any | has none |
| `id` | none: the place says it | |
| any other | any | has no such field |

```
list = "[" item *( "," item ) "]"
item = *space [ name ] *space
name = any characters but ",", the first and the last of them not a space
```

An item with no name is not one, and a name given twice counts once, where it was first.

### What is not of its form

A line says nothing, and is a fault, when it is

- a line of the front matter that is neither a field nor only spaces
- a field whose value is not empty and not of the form its key asks for
- a field whose key a later line of the front matter has too
- the first line of a file, when it is `---` and no other line is

A line that holds bytes that are not UTF-8 is a fault too, and says what it says with U+FFFD in their place.

What is left is what the file says. So every file at a place says what one note is, and a fault costs what its own line would have said and nothing more. A fault is named by the note's place and the line's number from 1, and a line is one fault however many ways it is one.

**Note.** A file without front matter has no fault. It is a note with no title that says its text, and writing a title into it loses nothing.

**Note.** A fault is what LLMemory cannot take, and not what its writer did not mean. `summry: x` is a field of the user's own.

### When files are read

LLMemory knows notes as their files were when they were last read. They are read when a reading is asked for, and when a brain is made or brought up to a new version.

After a reading of all the files, the notes are those whose files are there, and each is what its file says. A note that was there before and is there still is the same note. A note whose file is gone is gone, as if [deleted](../LLMEMORY-1/SPEC.md#notes-that-change) by a caller who insists, and one whose file is new is new. The answer to the reading names every fault and every stray there is, in the order of paths by code point and then of lines, whether or not it was there at the reading before. Reading changes no file.

A reading is refused, and changes nothing, when `cortex/` is not a folder that is there, or when a folder or file in it, outside `.trash/` and `.archive/`, cannot be read. The refusal names the path.

**Note.** What cannot be looked at is not known to be gone. A disk that is not there, or a folder closed to whoever runs LLMemory, would otherwise be a brain whose every note was deleted, and with the notes what was learned of them, which no file gives back.

A caller may ask for a reading of some files by their paths. Each is a reading by itself of that one file, and is refused when nothing is at the path, when it is no note's place, or when it cannot be read.

Opening a note reads its file and gives what it says then. Nothing else knows of it until the next reading. When the file is gone there is no such note to open, and when it cannot be read the opening is refused.

### What an operation writes

An operation that changes a note takes its file as it is at that moment, and what it writes is known from then on. It is refused when a file it would write, move or rewrite a citation in has a fault, and the refusal names the first. When it writes a note's file, the file is

```
file  = "---" LF 1*( key ": " value LF ) "---" LF LF text
LF    = a line feed
```

with the fields in the order of the table of keys, any other after them by code point. `title`, `priority`, `tags` and `summary` are always written, and another when the note has it. A list is written `[a, b]` and a source as an array.

Such a file reads back, without a fault, as the note the operation meant ([proof](proof/PROOF.md#3-what-is-written-reads-back)). An operation is refused when it gives a value that no file could say:

| Given for | Refused |
|---|---|
| `title`, `summary`, or a field of the user's own | a text with a line feed or a carriage return in it |
| an item of `tags`, `entities`, `promoted_from` or `governs` | that, one with a `,` in it, or one of nothing but spaces |
| `source` | an empty text |
| any of them | what is not a text, or for a list a list of texts. A number or a boolean given for a field of the user's own is the text of it |

Spaces at the ends of what is given are no part of it, and empty lines at the start of a text are dropped, as when a file is read. `invalidated_reason` and `trashed_reason` hold the first 200 characters of the reason given, each line feed and carriage return in it a space.

**Note.** A line that LLMemory could not take would be gone from the file it writes next. The one who wrote it is told instead, and mends the file by hand.

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) gives what a note is and what happens to its links when it goes. Its front matter and its text are read by the rules here.
- [LLMEMORY-3](../LLMEMORY-3/SPEC.md) looks for words in the title, the summary and the text. A fault takes the words of its line out of the title or the summary.
- [LLMEMORY-4](../LLMEMORY-4/SPEC.md) gives the form of an action. A note whose `governs` is a fault governs none, and the reading says so.

## Alternatives considered

- **Refusing the file and keeping what was read before.** What a note says then depends on what was read and when, and not on its file. A brain made anew from the same files would not have the note at all.
- **Refusing the file and knowing the note without a text.** It keeps the note's links and loses its whole text for one line. The text is the part nobody got wrong.
- **Refusing every reading while one file is at fault.** One slip in one file stops what was changed in the others from being known.
- **Keeping lines that are not understood when the file is written.** The line would have to be put back at some place among the others, and one that repeats a key would come to say something once the other was taken out.
- **YAML.** Its forms for one list are several, a word such as `no` is a boolean in it, and a mistake can change what the lines after it are. Here a line stands by itself, which is what lets a fault cost one line.
- **Taking a file that moved for the same note.** Two files that hold the same can both be meant, and one that also changed would not be known again. `migrate_note` is how a note is moved with what was learned of it.

## Notes

**Note.** A note moved by hand is a note gone and a new one, and what was learned of the first goes with it. The same is so of a folder taken away while its files are read. Only a missing `cortex/`, and what cannot be read, are told apart from what was deleted.

**Note.** Whether the sources a note gives have changed since is kept by LLMemory from looking at them, and is decided nowhere here. It is in no file, so work that keeps such a thing should not let a `source` that is a fault take it away.

**Note.** Some things here have no case, since a case has no form for them. An implementation holds these by tests of its own:

- a folder or a file that cannot be read, and symbolic links
- the layout of a file an operation writes, beyond that it reads back
- that a reading of some files is a reading of each by itself
- that making a brain and bringing it up to a new version read its files
