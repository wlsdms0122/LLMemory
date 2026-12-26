# Proof

What [the spec](../SPEC.md) says of its rules, proven from them. A file is a finite string of bytes, and a brain's files are a map F from paths to files.

## 1. Every file at a place says what one note is

Take a file at a place p. The place is that of one id: the parts of a place hold no `.` and no `/`, so joining them by `.` and parting the result at each `.` gives them back, and two places with one id are one place.

Taking bytes as UTF-8 with U+FFFD for the rest is defined for every string of bytes. So are dropping a first U+FEFF, taking CR LF and any other CR as LF, and parting at LF. Whether the first line is `---` and which is the next such line are then fixed, and with them the lines of the front matter and the text.

Each line of the front matter is one of three: only spaces, a field, or neither. Of the fields with one key only the last is left, and it says what its key's form makes of its value, or nothing. The forms are decided by the value alone. What no field says is by the last column of the table. So the note is fixed, and so is the set of faults: no step can fail and none has a choice. ∎

Call the note read(f), and the faults faults(f).

## 2. What the notes are after a reading depends on the files alone

Let a reading of all the files be done and not refused. The notes are then { id(p) ↦ read(F(p)) : p a place in F }, and the answer names faults(F(p)) for each such p, and the paths that are strays, in an order that is total. None of this has in it what was known before, when the files were changed, in what order they are looked at, or which of them were read before. Therefore

- two brains with the same files have the same notes after a reading, whatever each knew,
- a second reading right after the first changes nothing and names the same faults,
- a file need not be taken in again when its note is known and it holds what it held when the note was last known from it, whether by a reading or by an operation that wrote it.

The last holds since read has nothing in it but what the file holds. It does not hold of a file that is as it was at the reading before when an operation wrote it in between. ∎

What was learned of a note is not of this kind, and [LLMEMORY-1](../../LLMEMORY-1/SPEC.md#notes-that-are-away) says what becomes of it. With F known only in part the notes left out of the map would be no notes, though their files say otherwise, which is why a reading is refused when something cannot be looked at.

## 3. What is written reads back

Let n be what an operation means a note to be. It gives values that are not refused, or takes them from a file that has no fault. Let f be the file that is written of n. Then read(f) is n, and f has no fault.

*The lines.* No value has LF or CR in it. What may be given has none, and a reason has spaces for them. A value from a file is a part of one line, so it has no LF, and no file is read as having a CR. JSON writes both as escapes, so an array has neither. So each field is one line of f, no line but the two is `---`, since a field has a `:`, and the lines between them are the fields that were written.

*The start.* f begins with `---`, so no U+FEFF is dropped. It is written in UTF-8, so no byte is other than that.

*Each field.* The key is of the form of a key, by the table of keys, by what may be given, or because it was read as one. No key is written twice. The value is read without the spaces at its ends, and it had none: they are no part of what is given, and are taken off a reason last. A source may have them and is within a string of its array, where they are kept. By form: any text reads as itself, and is not empty, or is that of a field whose absence is the same as its emptiness. A list `[a, b]` is parted at its `,`, none of which is within an item, and each item is read without the space before it. An array of texts reads as those texts. `eager`, `lazy`, `true`, an id and a number in digits read as themselves, and a `template` is given as an id. A `source` that is one text is written as an array of one, so one that begins with `[` is not taken for an array.

*The text.* After the second `---` stand an empty line and the text. The empty lines at the start are dropped, and the text of n begins with none, so what is left is the text of n. A CR in a text that was given is read as LF, and what n says has LF for it, as what any file says does. ∎

## 4. Writing loses nothing that a file said

Let an operation take a file f without a fault, change some fields or the text, and write the note. By 3 what it writes reads back as read(f) with those changes. And every line of the front matter of f was a field that read(f) holds, or an empty one, or spaces: a line that was none of these is a fault, and f has none. So no line of f that was not changed is gone but one that said nothing. ∎

## 5. A fault costs its own line

Let f have front matter that is closed, and let f' be f with one line of the front matter taken out, one that says nothing and is a fault. If no other line has its key, read(f) = read(f'), since what is a fault says nothing and the other lines are each read by themselves. If a later line has its key, that later line says what it says in both. If the line is the last of its key, not of its form, and an earlier line has the key too, then f' says what the earlier one says and f does not. The earlier one is a fault in f for being written again, and costs its own line.

A line that is a fault for its bytes alone says something, and it costs only those bytes: read(f) is by its definition what the file says that has U+FFFD in their place. In a file whose front matter is not closed, no line is of the front matter, and the claim says nothing. ∎

## 6. A request is kept whole or not at all

Let F be the files and D the database when a request begins, and F' and D' what they are to be when it is kept. The request has a name that D does not hold. It keeps a journal J beside the database and goes by these steps, holding the lock that every writer of the brain holds:

1. J is begun with the name.
2. Before a place p is first written to, p is added to J with F(p), or with that nothing was there. Then p is written to.
3. The transaction is committed. It writes D', which holds the name, and SQLite makes all of it be there or none.
4. J is ended.

To settle J is to look whether the database holds its name. If so, J is ended. If not, F(p) is put at every p in J, and then J is ended.

*Cut short before 3 is done.* The database is D, without the name. Every p that differs from F(p) was written to, so it was added to J before. An entry of J that is itself cut short is the last one, and its p was not written to, so it is left out. Settling puts F(p) at every p in J and touches no other, so the files are F.

*Cut short after it.* The database holds the name, and every write to a file came before the commit. So the files are F', and settling leaves them.

*Settling cut short.* J is ended last, so it is whole until every p in it holds F(p), and nothing was written to the database. Settling again begins from a brain of the first kind and ends as it would have. When some F(p) cannot be put, J is not ended, and the same holds.

*Nothing comes between.* Whoever writes to the brain takes the lock, and settles a J that is there before anything else. So F and D are, for each request, what the one before it left whole, and no name but that of the last request committed is asked for. Whoever reads settles a J that is there first too, and waits for the lock to do so, which a request still at its steps holds. Whoever opens files beside the database holds the lock until it has read both, shared with others that do the same, so no request is at its steps in between. A lint and a listing of candidates do not, since they take long and every request would wait for them. They change nothing, and may tell of a fault that is only a request at its steps. ∎

The steps are taken to be there in the order they were done, which the system holds to for a process that ends and not for a machine that does.

## What is not proven

That a file at fault says what its writer meant with the line gone. A note whose `stale: ture` is a fault is not stale, and its answer says that a line was not taken. Whether the one who reads the answer mends the file is not LLMemory's to know.
