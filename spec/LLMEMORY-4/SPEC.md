# LLMEMORY-4: Notes that govern an action

Status: draft

## Summary

A note may say which actions it governs. When a caller is about to take such an action, or has just taken it, LLMemory gives the note along with its answer, without being asked for it. This spec decides how a note says so, when a note is given, when it is held back for having been given already, and what becomes of what a note governs when notes change.

## Motivation

What a text brings to mind is decided by its words ([LLMEMORY-3](../LLMEMORY-3/SPEC.md)) and by links ([LLMEMORY-2](../LLMEMORY-2/SPEC.md)). Both need someone to ask. A note on how knowledge should be written is needed when a note is being written, and whoever is writing one has a text about its subject in hand and not about writing. Nothing in that text leads to the note, and whoever forgot that the note exists does not ask for it.

LLMemory is there at that moment, since notes are written through it. It is the only one that is, so its users cannot do this for themselves: they would have to remember to ask, which is what was forgotten.

Which notes govern an action cannot be learned from use. A note that is not opened when it is needed leaves no trace of having been needed. So a user says it, and LLMemory keeps to what was said.

## Rules

### What a note governs

An action is something a caller does, and has a name:

```
action = letter *( letter / digit / "_" )
letter = "a" to "z"
digit  = "0" to "9"
```

A note's front matter lists the actions the note is about under `governs`, as a list of names. A name given twice counts once. A note without the field, or whose list is empty, names none.

A note governs an action when it names the action and is not [stale](../LLMEMORY-1/SPEC.md#what-a-note-has).

Any name of this form may be given. The name of an operation of LLMemory is the action of asking for that operation. What any other name stands for is its users' to say, and LLMemory does not know whether anything goes by it.

A list with a name of another form is refused:

| Given by | Refused |
|---|---|
| an operation | the operation, as any other that is not of its form |
| the note's file, when the notes are read from their files | that note, by name. What was known of the note stays as it was |

### Actions a request takes

| Request | Actions |
|---|---|
| applying operations, whatever comes of it | the name each of them gives |
| a dry run of operations, whatever comes of it | the name each of them gives |
| a description of an operation there is | its name |

A request that is refused before its operations can be told apart takes no action.

### What is given

The answer to a request gives the notes that govern an action the request takes, less those that are held back. Each is given once, with its id, title and summary, in the order of ids by code point. They are given beside what the answer otherwise says, and change nothing in it.

Which notes govern the actions is told from the notes as they are when the request is done. What an operation of the request changed counts, and what was undone does not.

A note is held back when the request carries a session label and, no more than G before the request, one of these happened under the same label:

- the note was opened by [a retrieval that is an event](../LLMEMORY-1/SPEC.md#evidence-from-reading)
- the note was given by a request, for this action or another

G is what [`activation.window_gap_sec`](../LLMEMORY-1/SPEC.md#parameters) is when the request is made, and times are whole seconds. A note is told by its id here, so one that was renamed since has been neither opened nor given. A request that carries no label holds nothing back, since nothing tells who made it.

**Note.** What was read a moment ago need not be brought to mind again, and a line that comes each time is soon not read. Holding back by time and not by activity window matters where one stretch of work goes on for hours: the note comes again once G has passed, by when what was read may be out of sight.

**Note.** Being shown by a search does not hold a note back. It was then one of several that share words with a text, and nothing said that it is about what is being done.

**Note.** A note held back is not given, so being held back does not put off when it comes again.

### Asking by name

The notes that govern an action may be asked for by its name, whatever it is a name of. The answer is all of them in the order above. Nothing is held back from one who asks, and asking is not giving: it holds nothing back later.

**Note.** This is how something other than LLMemory brings notes to mind for an action of its own, such as a commit: it asks by a name that its users write in the notes.

### What giving leaves alone

Giving a note is not opening it or showing it, and is not an event of an [activity window](../LLMEMORY-1/SPEC.md#evidence-from-reading). It changes no strength and no weight, and no answer that another spec decides.

### Notes that change

| Operation | What the notes name afterwards |
|---|---|
| a note is made, or its front matter is set | what the operation gives. Setting other fields leaves `governs` as it was |
| rename or move a to x | x names what a named |
| merge a into b | b names what b named and then what a named |
| split a into n notes | if a keeps some of its text, a names what it named and the others name nothing. Otherwise each of the n notes names what a named |
| delete a | what a named goes with it |

A merge does this whether or not a is stale, and leaves b as stale as it was.

**Note.** Text that was about an action is still about it after a merge or a split, and LLMemory cannot tell which part was. So nothing named is lost, and what one note no longer has to do with is its user's to take off ([proof](proof/PROOF.md#3-no-action-is-left-without-the-note-it-had)).

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) gives what a note is, when it is stale, what opens a note, and G. What a note governs is not a link. A link joins two notes, and an action is not a note.
- [LLMEMORY-2](../LLMEMORY-2/SPEC.md) and [LLMEMORY-3](../LLMEMORY-3/SPEC.md) decide what a text brings to mind. Nothing here changes an answer of theirs.

## Alternatives considered

- **Learning it from use.** On one agent's record of 2,481 writes, knowing which operation it was said almost nothing about which notes had been opened in the ten minutes before it: they were among five guesses 29.5% of the time with it and 29.2% without. A habit that is missing leaves nothing to learn from.
- **Conditions on what the operation does,** such as giving the note only when a text grows a lot. Each is a rule of its own to keep, and which signs matter is what the note is there to say.
- **A link of its own kind.** It would need notes that stand for actions, and every rule about links would have to say what it does with them.
- **A weight that falls when a note is given and not opened.** A summary can be enough by itself, so a note left closed is not one that failed. What was said by hand is then taken back by hand.
- **Holding back for the whole of an activity window.** One stretch of work can last for hours, and the note would come once at its start.
- **Names in any spelling.** `create-note` would then be a name that nothing goes by, given for `create_note`, and nobody would be told.

## Notes

**Note.** What it was made for shows on that record. One note says how notes are to be written, and it had been opened in the ten minutes before 12 of 121 notes made and 23 of 2,383 notes changed. Openings longer before were not counted. Whether giving it changes what is written is not measured yet, and what is given is kept for a time so that it can be.

**Note.** A name that nothing goes by is not found out. Asking for the description of an operation shows whether a note comes with it.

**Note.** A case applies operations and asks by name. That a dry run and a description give the same notes in the same way, and that a file with a name of another form is refused, an implementation holds by tests of its own.
