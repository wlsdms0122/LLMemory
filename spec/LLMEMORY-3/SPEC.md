# LLMEMORY-3: Which notes a text matches

Status: accepted

## Summary

A text finds notes by the words the two share. This spec decides which words of a text are looked for, when a word in a note is the same word in another form, and in what order the notes that match come. Each word looked for is cut to a stem, the beginning its forms share, and is met by every word that starts with it.

## Motivation

[LLMEMORY-2](../LLMEMORY-2/SPEC.md) starts from the notes a text matched, the best first. What a text matches is worked out from an index that only LLMemory holds, so only LLMemory can decide it.

Suppose a word is met only by the very same word. Korean writes a particle or an ending onto the end of a word, so `가중치가`, `가중치를` and `가중치` are three words, and a text that asks with one does not find a note that writes only another. A user cannot mend this from outside. The one who asks does not know which form the note wrote, and the one who wrote the note cannot write every form.

## Rules

### The words of a text

A query is given as a text, or as an expression of the index's own language when its caller says so. This spec is about texts.

A word of a text is a letter or a number and then the longest run, of at least one character, of letters, marks and numbers after it. Those are the general categories L, M and N of Unicode 15, and a character that a later Unicode adds may be taken either way. A character is a code point, and a text is taken as it is written, without composing or decomposing it. A word is taken in lower case, each character by itself whatever stands beside it, so `ΟΔΟΣ` is `οδοσ`. Then the words in this table are left out:

| | |
|---|---|
| Korean | `그리고` `하지만` `그런데` `그래서` `그러면` `이게` `저게` `이거` `저거` `뭐야` `있어` `없어` `해줘` `해봐` `하자` `이렇게` `저렇게` `이런` `저런` `정도` `우리` `너가` `니가` `내가` `근데` |
| English | `the` `and` `for` `with` `this` `that` `are` `was` `were` `will` `have` `has` `had` `been` `from` `not` `but` `can` `get` `got` `you` `your` `they` `them` `their` `our` `out` `off` `about` `just` `into` `what` `when` `where` `which` `than` `then` |

The cues of a text are the first 15 of its different words, ordered by how often each occurs, the most often first, and between equals by where each first occurs.

### The stem of a cue

Let t be how many Hangul syllables, U+AC00 to U+D7A3, a cue ends with. The stem of the cue is what is left when its last min(2, t) characters are cut, or its first two characters when fewer than two would be left.

| Cue | Stem |
|---|---|
| `가중치를` | `가중` |
| `저장소가` | `저장` |
| `노트` | `노트` |
| `llmemory는` | `llmemory` |
| `links` | `links` |
| `über` | `über` |

A text looks for the stems of its cues, each once, in the order of the cues.

**Note.** A stem is not a root, and need not be a word. Where the forms of a word are one beginning with an ending of one or two syllables after it, and the beginning is of two characters or more, the stem stands at the start of every form ([proof](proof/PROOF.md#1-an-ending-of-one-or-two-syllables-never-hides-a-word)).

### What is searched

These are given, beside [what a note has](../LLMEMORY-1/SPEC.md#what-a-note-has):

| Of a note | What it is |
|---|---|
| title, summary | what its front matter says of it, one line each |
| retrieval terms | what it is to be found by beside its own words, each accepted for it before: an `alias`, another name for what it is about, or a `cue`, a question it answers |
| headings | the lines of its text that are one to six `#`, white space and then a title, outside fenced code |

Fenced code begins at a line of at most three spaces, then three or more `` ` `` or three or more `~`, and then anything, but no `` ` `` after a fence of them. It goes on to the next line of at most three spaces, then at least as many of the same character, and then nothing but white space, or to the end of the text when there is none.

Each note is searched as several entries: one that holds its title, its summary, its whole text and its retrieval terms, and one for each heading that holds the text from that line to the next heading, of whatever level. An entry's words are what the `unicode61` tokenizer of SQLite's FTS5 makes of it with `remove_diacritics 2`. A stem is made into words the same way. A stem of one word occurs in an entry at every word that starts with it. A stem of several occurs where the entry has those words one after another in its title, its summary, its text or its terms, the last of them starting with the stem's last. A stem of none occurs nowhere. The terms are one after another in the entry, the aliases and then the cues, each kind by code point.

**Note.** The tokenizer's words are the longest runs of letters and numbers, in one case and without diacritics, by the tables of Unicode 6.1. It takes a character those tables do not know, such as a recent emoji, for a letter. It parts a word at some marks, which is the only way a stem is made into several.

A note matches a text when it is not stale and a stem occurs in one of its entries. A caller may ask that stale notes match too, or that only notes with some tags, or without some, do. That changes which notes match and no score.

### The order of the match

An entry's score for a text is BM25 over the stems p that the text looks for:

```
score(e) = Σ idf(p) · f · 2.2 / (f + 1.2 · (0.25 + 0.75 · |e| / avg))
idf(p)   = ln((N - n + 0.5) / (n + 0.5)), or 0.000001 where that is not greater than 0
```

where f is how often p occurs in e, |e| is how many words e has, avg is the mean of |e| over every entry, N is how many entries there are, and n is in how many of them p occurs. Entries of stale notes are counted in N, n and avg.

A note scores what its best entry scores, rounded to the nearest number of nine decimal places, a half going up. The notes that match are ordered by the greater score, and between equals by the id that comes first by code point. An answer of at most k notes is the first k, where k is a whole number not less than 0. Asking for fewer is refused.

A note that is [away](../LLMEMORY-1/SPEC.md#notes-that-are-away) is no note: it has no entry, so it is counted in nothing here.

**Note.** A stem is met by at least as many entries as the word it was cut from, so its idf is not greater while there are under a million entries ([proof](proof/PROOF.md#4-a-stems-idf-is-not-greater-than-its-cues)). A stem that many words start with says little and is counted for little.

### Notes that change

| Operation | What becomes of the retrieval terms |
|---|---|
| a note is made | it has none |
| rename or move a to x | they go with it |
| merge a into b | b has its own and those of a. One of the same kind and words that both had is one |
| split a into n notes | they stay with a when it keeps some of its text. Otherwise the caller says of each to which of the notes made it goes, or to none, and it is a term of theirs once it is accepted for them. The split is refused while nothing is said of one |
| delete a | they go |

**Note.** A term was accepted for one text. After a merge that text is part of b's. After a split LLMemory cannot tell which part it was about.

**Note.** How a term is accepted is not decided here. A case has no form for saying where a term goes in a split, so an implementation holds that by a test of its own.

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) decides when a note is away, and keeps its terms until it is back or an operation ends it.
- [LLMEMORY-2](../LLMEMORY-2/SPEC.md) starts its walk from the notes this spec finds, in their order.
- [LLMEMORY-6](../LLMEMORY-6/SPEC.md) takes a note's own title and text as a text, and the notes it matches as near to it by their words.

## Alternatives considered

- **A list of particles to cut.** It finds as much. It is a rule for each particle, an ending that is not in it hides the word as before, and which endings belong in it is never finished.
- **Cutting only when what is left is itself a word of some note.** It keeps `데이터` from being cut to `데이`. It found no more, and what a text looks for would change with every note written.
- **Looking for every beginning of a cue at once.** A long word would count once for each of its beginnings, and so for more than a short one.
- **Scoring the whole note, or adding the scores of its entries.** A note on many things then comes before the note with the one section that answers. Adding found clearly less.
- **Choosing groups of notes first, then notes inside them.** Groups by axis, by tag and by how notes are linked were tried. None found more, and by axis less. Most of the notes that are linked at all fall into two groups, so there is little to choose between, and all the notes together are few enough that nothing is saved by not looking.
- **Letting what a session asked just before count for a part of the score.** What came before is the caller's. The caller knows whether it still asks about the same thing, and says in the text as much of it as bears on the question, and LLMemory could only guess. Measured on ten weeks of one agent's record, 1739 queries and 2166 openings, with the words of the query before at a quarter of the weight, about 1 in 100 more of the notes opened after a query stood among its first five or ten. The notes that three language models needed for 40 pieces of work, told apart from what was merely opened, were not seen to be found any more often.

## Notes

**Note.** That this chooses well is measured and not proven, on one agent's 735 notes, most of them in Korean. Its notes carry questions and aliases a language model had written for each, so each was asked with the retrieval terms left out of what is searched, to see whether its own note is among the first five. Nothing LLMemory had answered decided which these were. With whole words 63% of 329 questions found their note, and with stems 77%. Of 2325 aliases it was 57% and 67%.

**Note.** On the same agent's record of ten weeks, 598 texts were asked again and the notes read after them looked for among the first five. Whole words found 26% and stems 27%, which is no more than the comparison can tell. That agent asks in nouns and not in sentences, and what it read was partly chosen by having been shown by whole words.

**Note.** `_` parts words, so a name written with it is looked for by its parts, wherever they stand. On the record this lost nothing.

**Note.** An ending of three syllables or more leaves part of itself on the stem: `저장소에서는` is cut to `저장소에` and does not meet `저장소를`. And words that are not forms of one another can share a beginning: `데이터` looks for `데이`, which `데이트` starts with. The measure counts what both cost.

**Note.** In double precision the same terms added in another order can give sums that differ in the last bits, and which do depends on the machine. Rounding makes them equal, but for a pair whose score lies within those bits of where the rounding turns, about one equal pair in a hundred thousand. An implementation that works the score out exactly has none. The cost is to texts whose every stem is in half the entries or more. They are scored by the least idf, which leaves about three digits before the ninth place, so near scores among them come out equal and the id decides.

**Note.** Which entry of a note is shown as the one that matched is not decided here.

**Note.** That a stem in many entries counts for little has a likeness in human memory, where a cue tied to much brings back little ([background](background/BACKGROUND.md)).
