# LLMEMORY-5: Notes and their files

Status: accepted

## Summary

A note is a file, and what the note says is worked out from the file and from nothing else. This spec decides the folder a brain is kept in, which files are notes, what a file says for whatever it holds, when files are read, and how an operation writes one so that it reads back as what was meant. No file is refused for how it is written: what is not of its form says nothing, and is reported by its line.

## Motivation

Every rule about notes begins from what a note says, and [the principle](../README.md#what-llmemory-is) is that its file says it. People edit the files by hand, so a file can hold anything. Two people doing the work would part at the first file that is not as an operation writes it. One would refuse the file and go on with what it said before, so that what a note says depends on which of its versions happened to be read, and two brains with the same files answer differently. Another would refuse to read any file until this one is mended.

Its users cannot settle this from outside. They see the answers and not that a note has been answering from a text that is no longer there.

An operation is refused when it is not of its form, because whoever gave it is there to give it again. When a file is read, whoever wrote it may be long gone, and refusing it keeps from everyone else what the rest of the file says plainly.

The other way round has the same need. What an operation gives becomes lines of a file. A title of two lines, written as it was given, is a title and then whatever the second line says, such as that the note is locked.

## Rules

### The bundle

A brain is kept in a folder, its **bundle**, and the brain's home is where that folder is. A bundle holds:

| Entry | What it holds |
|---|---|
| `cortex/` | the notes' files |
| `data/` | the database `memory.db`, with what is worked out from the files, what is learned from use and when the notes changed, and the files that go with it |

Any other entry is not read and is left as it is.

Nothing LLMemory keeps in a bundle says where the bundle is. A bundle that is moved, or copied while nothing writes to it, answers as it did where it was.

A command given a folder with no `data/memory.db` refuses, except `init`, which makes what is missing of a bundle and leaves what is there.

**Note.** A bundle is named with the extension `.llmemory`, such as `brain.llmemory`, so that what it is shows in its name. LLMemory reads what a bundle holds and not its name, so no command refuses another name.

**Note.** `cortex/` alone is not the brain. What is learned from use and when the notes changed are in `memory.db` and cannot be worked out from the files again. SQLite keeps recent transactions beside the database, in `memory.db-wal`, until it copies them in, so a copy of `memory.db` alone may lack them; SQLite's backup copies it whole.

**Note.** A bundle holds no manual. How LLMemory is used is the command's to say, in its help, and a copy kept in a bundle would go on describing the version that wrote it.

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

`cortex/` may be a symbolic link to a folder. Below it, a link to a file is a file that holds what that file holds, a link to a folder is not entered, and a link that leads to nothing is a file that cannot be read.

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
| `source` | an array of strings by the grammar of JSON (RFC 8259), none of them empty and each a text of Unicode characters, when it begins with `[`, and otherwise any, which is one source. An empty array gives none | has no source |
| `template` | an id | follows none |
| `seed`, `locked`, `stale` | `true` or `false` | is not |
| `invalidated_at` | a whole number from 1 to 2^63 - 1, in digits: seconds since 1970 | has no such time |
| `invalidated_reason` | any | has none |
| `trashed_at` | as `invalidated_at` | has no such time |
| `trashed_reason` | any | has none |
| `id` | no value is of its form, since the place says it | |
| any other | any | has no such field |

```
list = "[" item *( "," item ) "]"
item = *space [ name ] *space
name = any characters but ",", the first and the last of them not a space
```

An item with no name is not one, and a name given twice counts once, where it was first.

### What is not of its form

A line of the front matter says nothing, and is a fault, when it is

- neither a field nor only spaces
- a field whose value is not empty and not of the form its key asks for
- a field whose key a later line of the front matter has too

Two other lines are faults, and are taken as told above:

- a line that holds bytes that are not UTF-8, with U+FFFD in their place
- the first line of a file, when it is `---` and no other line is. It is part of the text, as every line of that file is

What is left is what the file says. So every file at a place says what one note is, and a line of the front matter that is a fault costs what that line would have said and nothing more ([proof](proof/PROOF.md#5-a-fault-costs-its-own-line)). A fault is named by the note's place and the line's number from 1, and a line is one fault however many ways it is one.

**Note.** A file without front matter has no fault. It is a note with no title that says its text, and writing a title into it loses nothing.

**Note.** A fault is what LLMemory cannot take, and not what its writer did not mean. `summry: x` is a field of the user's own.

### When files are read

LLMemory knows notes as their files were when they were last read. They are read when a reading is asked for, and when a brain is made or brought up to a new version.

After a reading of all the files, the notes are those whose files are there, and each is what its file says. A note that was there before and is there still is the same note. A note whose file is gone is [away](../LLMEMORY-1/SPEC.md#notes-that-are-away), and is no note until its file is back. One whose file is back is the note it was, whatever the file says now, and one whose file is new is new. The answer to the reading names every fault and every stray there is, in the order of paths by code point and then of lines, whether or not it was there at the reading before. Reading changes no file.

A reading is refused, and changes nothing, when `cortex/` is not a folder that is there, or when a folder in it or a file at a place cannot be read. What is in `.trash/` and `.archive/` is not looked at. The refusal names the path.

**Note.** A reading changes the notes, so it is not upkeep, and when it is asked for matters. A file that is gone at one reading and back at the next is a note that no answer had in between, with what was learned of it still there.

**Note.** What cannot be looked at is not known to be gone. A disk that is not there, or a folder closed to whoever runs LLMemory, would otherwise be a brain that knows nothing and says so as if that were the answer.

A caller may ask for a reading of some files by their paths. Each is a reading by itself of that one file, and is refused when nothing is at the path, when it is no note's place, or when it cannot be read.

Opening a note that is known reads its file and gives what it says then. Nothing else knows of it until the next reading. When the file is gone there is no such note to open, as there is none when a file is there that was not read yet, and when it cannot be read the opening is refused, with that of every note asked for beside it.

### What an operation writes

The operations of a request are done one after another, each as if the request were only what is left of it by then, and all of them are kept or none. What is not kept leaves every file as it was.

So it is with a request that is cut short, by its process ending or by a commit that fails. The commit of its transaction is what keeps it, with every file it wrote ([proof](proof/PROOF.md#6-a-request-is-kept-whole-or-not-at-all)). When it was not committed, the next command first puts back each file as it was before the request, and then does what it was asked. While one of them cannot be put back every command is refused, and the refusal names its path.

A dry run of a request gives the answer that doing it would, and leaves every note and every file as it is.

An operation goes by the notes as they are known: which there are, and which cite which. The files it needs it takes as they are at that moment, and what it writes is known from then on. It is refused when

- `cortex/` is not a folder that can be looked into
- the file of a note it changes, or of one known to cite a note that it renames, is not there
- the file of one of these, or of a note it ends, cannot be read
- one of those files says that its note is `locked`
- one of those files has a fault. The refusal names the first, in the order in which a reading names them
- it would make a note, or give a note another id, where a file is already, though the file was not read yet
- it would end a note that is away, and a file is at its place that was not read yet
- it would make a note below a link to a folder, where no reading comes

An operation that neither writes a file nor ends a note, such as a proposal of a link, is held to the first of these alone. A note whose file is gone can still be deleted, or merged into another, before the next reading and after it.

When it writes a note's file, the file is

```
file = "---" LF 1*( key ": " value LF ) "---" LF LF text
LF   = a line feed
```

with the fields in the order of the table of keys, any other after them by code point. `title`, `priority`, `tags` and `summary` are always written, and another when the note has it. A list is written `[a, b]` and a source as an array. Where the file was a link, the link is replaced by the file, and what it led to stays as it is.

Such a file reads back, without a fault, as the note the operation meant ([proof](proof/PROOF.md#3-what-is-written-reads-back)). So an operation gives only what a file can say:

| Given for | What may be given |
|---|---|
| `title`, `summary` | a text with no line feed or carriage return in it |
| `priority` | `eager` or `lazy` |
| `tags` | a list of one text or more, each with a character that is not a space, and with no `,`, line feed or carriage return in it |
| `entities`, `promoted_from`, `governs` | such a list, or an empty one. For `governs` each text is an action |
| `source` | a text or a list of texts, none of them empty. Each is kept as it is given |
| `template` | the id of a note there is |
| the text of a note, a reason | a text |
| a field of the user's own | a text as for `title` with a character that is not a space, or null, which takes the field away. The key is of the form `key` |

Anything else is refused, a number or a boolean among it, and so is any other key of the table when it is given as a field. Which operation gives those, and which of these an operation may leave out, is not decided here. For one that may be left out beside the operation's name, null is leaving it out. But for a source and the text of a note, spaces at the ends of what is given are no part of it. An operation may ask more than this of what it is given and of the notes it names, and then its description says what.

A text that is given whole, to make a note or to stand for merged ones, is written less the empty lines at its start, which a file does not say, and with one line feed in place of all the spaces and line ends at its end.

`invalidated_reason` and `trashed_reason` hold the first 200 code points of the reason given, with a space for each line feed and carriage return in them, less the spaces that are then at the ends.

**Note.** A line that LLMemory could not take would be gone from the file it writes next. The one who wrote it is told instead, and mends the file by hand.

**Note.** A number can be written several ways, such as `1` and `1.0`, and what a caller wrote is often lost before LLMemory sees it. So the caller gives the text.

**Note.** A file that was edited by hand after a request was cut short, and before the next command, is put back too when the request had written it. Nothing tells the two changes apart.

**Note.** A disk that loses what was written to it, as when the power goes, can lose the files of a request that was committed, or what was kept to put them back. What is said of a request that is cut short is said of its process and not of the machine.

**Note.** Without the first of these, the first note made while a disk is not there would make `cortex/` again, and the next reading would find every other note away.

**Note.** A tag may have been given an old name by which it is still asked for. A tag that an operation gives by that name is written by the new one. A file that has the old name says the old name. How tags are renamed is not decided here.

**Note.** A citation written by hand since the last reading is not known, and is not rewritten when its note is renamed. Looking at every file at each operation would find it. It would also make every operation cost what a reading does.

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) gives what a note is and what happens to its links when it goes. Its front matter and its text are read by the rules here.
- [LLMEMORY-3](../LLMEMORY-3/SPEC.md) looks for words in the title, the summary and the text. A line that says nothing gives no words to the title or the summary.
- [LLMEMORY-4](../LLMEMORY-4/SPEC.md) gives the form of an action. A note whose last `governs` is not of its form governs none, and the reading says so.
- [LLMEMORY-10](../LLMEMORY-10/SPEC.md) holds what a file says against what it said before, and keeps when that changed.

## Alternatives considered

- **Refusing the file and keeping what was read before.** What a note says then depends on what was read and when, and not on its file. A brain made anew from the same files would not have the note at all.
- **Refusing the file and knowing the note without a text.** It keeps the note's links and loses its whole text for one line. The text is the part nobody got wrong.
- **Refusing every reading while one file is at fault.** One slip in one file stops what was changed in the others from being known.
- **Keeping lines that are not understood when the file is written.** The line would have to be put back at some place among the others, and one that repeats a key would come to say something once the other was taken out.
- **YAML.** Its forms for one list are several, a word such as `no` is a boolean in it, and a mistake can change what the lines after it are. Here a line stands by itself, which is what lets a fault cost one line.
- **Taking a file that moved for the same note.** Two files that hold the same can both be meant, and one that also changed would not be known again. `migrate_note` is how a note is moved with what was learned of it.

## Notes

**Note.** A note moved by hand is a note that is away and a new one. What was learned stays with the old id, and is there again when the file is moved back. So it is when a note was renamed by an operation and its old file is then put back by hand: what was learned went to the new id.

**Note.** Whether the sources a note gives have changed since is kept by LLMemory from looking at them, and is decided nowhere here. It is in no file, so work that keeps such a thing should not let a `source` that is a fault take it away.

**Note.** Some things here have no case, since a case has no form for them. An implementation holds these by tests of its own:

- a folder or a file that cannot be read, and symbolic links, read or written
- which fault or path a refusal names
- requests of several operations, dry runs, and that one that is not kept, or is cut short, leaves the files as they were
- the operations a case has no event for, and what they take for a text
- what an operation asks beyond what is told here, and that its description says it
- the layout of a file an operation writes, beyond that it reads back
- that a reading of some files is a reading of each by itself
- that making a brain and bringing it up to a new version read its files
