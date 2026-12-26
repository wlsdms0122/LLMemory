# LLMEMORY-10: When a note changed

Status: accepted

## Summary

A note's file says what the note says now. This spec says what LLMemory keeps of when it came to say that: when the note was made, and when what it says last changed.

## Motivation

A file has a time of its own, and it is that of the file. Checking out a branch, copying a folder or writing every file in a new layout gives each file a new time and changes no note. Whoever asks which notes have not been touched for a year is then told that all of them were touched yesterday, and nothing in the files says otherwise.

It cannot be made up for outside. A caller knows its own requests and not those of others, nor what was changed by hand, and it does not learn that a note has another id since. Two people doing the work would also part on what a change is: one would count a file that was written again, and another would not.

## Rules

Times in this spec are whole seconds. One that is not is cut down to one.

### What a change is

What a note says is what [its file says](../LLMEMORY-5/SPEC.md#what-a-file-holds): what each key gives, and the text. Two files say the same when an operation [would write the same file](../LLMEMORY-5/SPEC.md#what-an-operation-writes) for both, so the order of the fields, the spaces around a value and the kind of line end make no difference. Nor does [a line at fault](../LLMEMORY-5/SPEC.md#what-is-not-of-its-form), which says nothing.

LLMemory holds what a file says against what the note said when LLMemory last took it from its file. It does so at every reading, and before and after an operation, for each note that the operation changes and each that was last known to cite a note it gives another id, whether or not their files are written.

| What it finds | What that is | When it was |
|---|---|---|
| at a reading, a note of which nothing is kept | the note was made by hand | the time of the file |
| at a reading, or before an operation, that the note says something else | the note was changed by hand | the time of the file |
| after an operation, a note that the operation made | the note was made by the operation | the time of the request |
| after an operation, that the note says something else | the note was changed by the operation | the time of the request |
| that the note says what it said | no change | |

The time of the file is when the file was last written. Where that is later than the time LLMemory looks at it, or earlier than when the note was [last edited](#when-a-note-was-made-and-edited), it is the time LLMemory looks at it instead.

An operation that gives a note or a tag another name writes the new name in the notes that use the old one. That is no change of those notes, nor of the note that is renamed. What was changed in them by hand before is one.

**Note.** A file that says something else and then again what it said, with no look at it between, is no change. An operation that looks at other notes alone is none. LLMemory sees what is there when it looks.

**Note.** The time of a file can be earlier than the last edit when a file is put back from a copy that kept its times.

### When a note was made and edited

A note was made at the time it was made, and it was **edited** last at the time of its last change, or when it was made if there was none. Both are given to whoever asks for them of a note there is. They are kept under its id, as what is learned of it is:

| What is done | The two times |
|---|---|
| the note is renamed or moved to another id | are those they were, under the new id |
| the note goes [away](../LLMEMORY-1/SPEC.md#notes-that-are-away) | are kept, and are those they were when it is back. What its file says by then is held against what the note said, of which no more is kept than that takes |
| another note is merged into it | are those of a note that the merge changed, if it says something else |
| it is split | a part is made by the split, and the note is changed when it keeps some of its text |
| it is deleted, or merged into another | go with it |
| it is brought back after it was deleted | are those of a note that is made then |
| its file was put in the trash by hand, and an operation brings it back | are those of the note that was away. If it says something else by then, it was changed at the time of the request |
| a note is made, or given the id, while one is away under it | are those of the new note |
| the index is made anew from the files | are kept, and each file is held against what its note said, as at any reading |

**Note.** A note that was deleted [has ended](../LLMEMORY-9/SPEC.md#which-note-is-meant), so the one that is brought back is another, whatever its text.

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) says when a note is away and what is another note under the same id.
- [LLMEMORY-5](../LLMEMORY-5/SPEC.md) says what a file says, when files are read and what an operation writes. Marking a note stale changes what its file says, so it is a change.
- [LLMEMORY-9](../LLMEMORY-9/SPEC.md) keeps what was asked and read. That is use and this is not, so the two are kept apart.

## Alternatives considered

- **Taking the time of the file for that of the note.** A checkout, a copy or a new layout moves it and changes no note.
- **Writing the times into the file.** Then every change is two, and a file that is moved by hand between brains brings along the times of changes that were not made there.
- **Counting a file with other bytes as changed.** A new layout of the front matter would date every note anew.
- **Counting a new name as a change of each note that uses it.** Renaming one note that many cite would make all of them look edited, and what they say by the name is what they said.
- **Keeping the text of each version.** A version control system does that for a folder of text files, and does it better.
- **Keeping the reason that a request gives for a change.** Of fifty drawn at random from those that one agent gave in a month, each of two raters found two that said something the note did not. What a later reader needs belongs in the note.

## Notes

**Note.** Some things here have no case, since a case has no form for them. An implementation holds these by tests of its own:

- that a tag that is renamed changes no note
- that a note that is brought back after it was deleted is made then, also when another is away under its id
- that the time of a file that is a link is that of what it leads to
- that making the index anew from files that were written again changes neither time
- that times are cut down to whole seconds
- that a request that fails changes neither time
