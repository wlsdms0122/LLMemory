# LLMEMORY-4: Notes that govern an action

Status: accepted

## Summary

A note may say which actions it governs. When a caller is about to take such an action, or has just taken it, LLMemory gives the note along with its answer, without being asked for it. This spec decides how a note says so, when a note is given, when it is held back for having been given already, and what becomes of what a note governs when notes change.

## Motivation

What a text brings to mind is decided by its words ([LLMEMORY-3](../LLMEMORY-3/SPEC.md)) and by links ([LLMEMORY-2](../LLMEMORY-2/SPEC.md)). Both need someone to ask. A note on how knowledge should be written is needed when a note is being written, and whoever is writing one has in hand a text about its subject and not about writing. That text need not share a word with the note, and whoever forgot that the note exists does not ask for it.

LLMemory is there at that moment whoever calls it, since notes are written through it. Its users would have to remember to ask, which is what was forgotten, or put something in front of every way they call it.

For an action that is not LLMemory's, such as a commit, something of the users' is there at that moment and can ask. With what there is without this it would have to hold the ids of the notes, and would be left with the wrong ones whenever a note is renamed, merged or split. A name that the notes carry goes where their text goes. A word agreed on and searched for goes with it too, but finds every note that speaks of a commit, and only the first few of them.

Which notes govern an action cannot be learned from use. A note that is not opened when it is needed leaves no trace of having been needed. So a user says it, and LLMemory keeps to what was said.

## Rules

### What a note governs

An action is something a caller does, and has a name:

```
action = letter *( letter / digit / "_" )
letter = "a" to "z"
digit  = "0" to "9"
```

A note names the actions it is about in the field `governs` of its front matter, which is a line of this form:

```
field = "governs:" *space "[" item *( "," item ) "]" *space
item  = *space [ action ] *space
space = a tab, or a character of the Unicode category Zs
```

A line of the front matter that begins with `governs:` is the field, and the last such line is the one that counts. An operation gives the field as a list of texts, each an action. A name given twice counts once. A note without the field, or whose list is empty, names none.

A note governs an action when it names the action and is not [stale](../LLMEMORY-1/SPEC.md#what-a-note-has).

Any name of this form may be given. The name of an operation of LLMemory is the action of asking for that operation. What any other name stands for is its users' to say, and LLMemory does not know whether anything goes by it.

What is of another form is refused, a bare name in place of a list among it:

| Given by | Refused |
|---|---|
| an operation | the operation, as any other that is not of its form |
| the note's file, when the notes are read from their files | the reading of that note, by the note's id |
| one who [asks by name](#asking-by-name) | the question |

What notes there are and what each says is given to the rules here, as it is to those of [LLMEMORY-1](../LLMEMORY-1/SPEC.md#what-a-note-has). What stands of a note after its file was refused is part of that, and is one question whatever the file was refused for.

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

- a note of its id was opened by [a retrieval that is an event](../LLMEMORY-1/SPEC.md#evidence-from-reading)
- a note of its id was given by a request, for this action or another

G is what [`activation.window_gap_sec`](../LLMEMORY-1/SPEC.md#parameters) is when the request is made, and times are cut down to whole seconds. A request that carries no label holds nothing back, since nothing tells who made it.

**Note.** What was read a moment ago need not be brought to mind again, and a line that comes each time is likely to stop being read. Holding back by time and not by activity window matters where one stretch of work goes on for hours: the note comes again once G has passed, by when what was read may be out of sight.

**Note.** Being shown by a search does not hold a note back. It was then one of several that share words with a text, and nothing said that it is about what is being done.

**Note.** Only the id is looked at, so a note renamed since it was opened comes once more under its new id. LLMEMORY-1 takes it for the same note, since a link that was lost would have to be learned again. Here all that is lost is a line said twice.

**Note.** G is read when the request is made and may be raised to 7,200 seconds, so an opening or a giving has to be known for that long whatever G was.

**Note.** A note held back is not given, so being held back does not put off when it comes again.

### Asking by name

The notes that govern an action may be asked for by its name, whatever it is a name of. The answer is all of them, each with its id, title and summary, in the order above. Nothing is held back from one who asks, and asking is not giving: it holds nothing back later.

**Note.** This is how something other than LLMemory brings notes to mind for an action of its own, such as a commit: it asks by a name that its users write in the notes.

### What giving leaves alone

Giving a note is not opening it or showing it, and is not an event of an [activity window](../LLMEMORY-1/SPEC.md#evidence-from-reading). It changes no strength and no weight, and no answer that another spec decides. That a note was given, when and under which label is part of the record of use, and counts for holding back alone. What a note names is no part of its text, so no text matches it.

### Notes that change

| Operation | What the notes name afterwards |
|---|---|
| a note is made, or its front matter is set | what the operation gives. Setting other fields leaves `governs` as it was |
| rename or move a to x | x names what a named |
| merge a into b | b names what either named |
| split a into n notes | if a keeps some of its text, a names what it named and the others name nothing. Otherwise each of the n notes names what a named |
| delete a | what a named goes with it |

A merge does this whether or not a is stale, and leaves b as stale as it was. A rename, and a split in which a keeps text, leave the note as stale as it was too. A note that is made, by a split or otherwise, is not stale, even when the one that was split is.

**Note.** Text that was about an action is still about it after a merge or a split, and LLMemory cannot tell which part was. So what was named goes on governing, unless its note is merged into a stale one, and what a note no longer has to do with is its user's to take off ([proof](proof/PROOF.md#3-no-action-is-left-without-the-note-it-had)).

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) gives what a note is, when it is stale, what opens a note, and G. What a note governs is not a link. A link joins two notes, and an action is not a note.
- [LLMEMORY-2](../LLMEMORY-2/SPEC.md) and [LLMEMORY-3](../LLMEMORY-3/SPEC.md) decide what a text brings to mind. What a note names and what is given change no answer of theirs.

## Alternatives considered

- **Learning it from use.** On one agent's record of 2,481 writes, each of one operation or more, knowing which operations they were said almost nothing about which notes had been opened in the ten minutes before: those were among five guesses 29.5% of the time with it and 29.2% without. A habit that is missing leaves nothing to learn from.
- **Conditions on what the operation does,** such as giving the note only when a text grows a lot. Each is a rule of its own to keep, and which signs matter is what the note is there to say.
- **A link of its own kind.** It would need notes that stand for actions, and every rule about links would have to say what it does with them.
- **A weight that falls when a note is given and not opened.** A summary can be enough by itself, so a note left closed is not one that failed. What was said by hand is then taken back by hand.
- **Holding back for the whole of an activity window.** One stretch of work can last for hours, and the note would come once at its start.
- **Names in any spelling.** `create-note` would then be a name that nothing goes by, given for `create_note`, and nobody would be told.

## Notes

**Note.** What it was made for shows on that record. One note says how notes are to be written, and it had been opened in the ten minutes before 12 of the 121 writes that made a note and 23 of the 2,383 that changed a section. One write can do both. Openings longer before were not counted. Whether giving it changes what is written is not measured yet.

**Note.** A name that nothing goes by is not found out. Asking for the description of an operation shows whether a note comes with it.

**Note.** Some things here have no case, since a case has no form for them. An implementation holds these by tests of its own:

- the field as a file writes it, and that a file or an operation with another form is refused
- what an operation that makes a note gives it to name
- that a dry run and a description give the same notes in the same way, and that a description of an operation there is not gives none
- that a request whose operations cannot be told apart, or that has none, takes no action
- that what was done and then undone does not count
- that each note comes with its title and summary, and the rest of the answer is as it would be
- that times are cut down to whole seconds
