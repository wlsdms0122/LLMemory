---
title: Dividing a note, and keeping its parts together
priority: lazy
tags: [innate, brain, memory, retrieval, fragmentation]
seed: true
locked: true
summary: When to divide a note, along what line, and how its parts lead to each other
---

This is about a note that has grown: when to divide it, where to cut, and what the parts need afterwards.

# Why divide

What a reading costs is set by how much one question brings into the context, and not by how much the brain holds. A brain may grow without end while each answer stays small. A long note works against that. Whatever it is opened for, all of it comes, and because it speaks of many things it answers each of them only halfway, and can stand before the short note that is about the one.

So knowledge is never cut to save room. It is divided so that a question opens only the part it is about.

# A part without links is lost

A person recalls a whole from a piece of it. The parts of a divided note can do the same only when each leads to the others. Until then the division has lost knowledge, even with every word still there.

Before cutting, say of each part what words would call for it. A part for which there are none should not be cut off. After cutting, each part needs three things:

- **A link to the others, or to a note that leads to them.** `split_note` links the parts it makes. Parts written by hand are linked by citing each other, and `query lint --code fragment-unlinked` finds the ones that are not.
- **Words to be found by**, where its own title and summary do not have them: `add_retrieval_terms`.
- **Where it came from**, when a lasting point was taken out of a record: `link_lineage` with the kind `promoted_to`.

# Three kinds of note

| Kind | What it answers | What calls for it | How long it lives |
|---|---|---|---|
| **Index** | what is there, and which note to open | the name of the subject | as long as its parts |
| **Principle** | what holds | an idea, or a situation that asks for a judgment | longer than the records it came from |
| **Record** | what happened, and when | a date, a name, a number | it may be used up |

A grown note is usually more than one of these at once. Take the records apart from each other, since they are alike and get confused, and raise what they have in common to a principle. With records alone there is no way in. With principles alone nobody can see any more why they hold.

An index holds what is where, and nothing else. Knowledge that gathers in it turns it back into the note that was divided.

What grows is the number of notes. A note made so that it must grow is already a fault.

# When to divide

Size is a sign and not a reason. Ask three things:

1. **How much of it is used when it is opened?** This comes first. A note opened whole for one section in ten is worth dividing. `consolidate candidates --kind costly` shows what openings give back.
2. **Is it made to be added to for ever?** Then divide it now, while that is easy, whatever its size.
3. **Do different questions lead to different sections?** Then each of them opens all the others.

Leave a long note whole when one question calls for it and it is read from end to end, as one argument or the story of one incident is. Close the finding with `dismiss_candidate`: `costly` where the note is to stay as long as it is, which answers every finding about its length, and `split` where it is not to be divided and may still be made shorter.

# Where to cut

Cut along what calls for the knowledge. Parts cut along another line are not found, however tidy they look.

- What is asked for by subject, such as a service, a module or a term, is divided by subject.
- What is asked for by time, such as a release or an incident, is divided by time, with the date in the id.
- What is asked for as a judgment goes to a principle of its own.

When a note mixes these, divide it by subject first and by time inside each subject. By time first, every part mixes the subjects again.

# Notes that are added to by date

A log or a digest is no exception for being append-only. Begin a new note for each period, write only to the present one, and leave the earlier ones as they are. Choose the longest period whose note stays short enough to be read whole, which for a busy log may be a day. When something comes back in period after period, raise it to a principle.

# How to do it

1. `split_note` cuts by sections. When everything stands under one heading, first arrange it under headings along the line you chose, with `patch_section`, and change no sentence while doing so.
2. Divide it with `split_note`. With `remainder: {"keep": true}` the note stays under its id with what was not cut, and whatever cites it still leads somewhere. Make it the index: what is where, citing every part.
3. See that nothing was lost by comparing the lines before and after, and not by eye. A line that fits no part is a sign that a part is missing. Stop and look at it, and do not put it under "other".
4. In the same piece of work, mend whatever reads or writes the note: prompts, scripts, other notes. Otherwise the next one to write puts everything back where it was.
