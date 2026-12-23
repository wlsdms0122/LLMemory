# LLMEMORY-3: Which notes a text matches

Status: draft

## Summary

A text finds notes by the words the two share. This spec decides which words of a text are looked for, when a word in a note is the same word in another form, and in what order the notes that match come. Each word looked for is cut to a stem, the beginning its forms share, and is met by every word that starts with it.

## Motivation

[LLMEMORY-2](../LLMEMORY-2/SPEC.md) starts from the notes a text matched, in the order of the match. What a text matches is worked out from an index that only LLMemory holds, so only LLMemory can decide it.

Suppose a word is met only by the very same word. Korean writes a particle or an ending onto the end of a word, so `가중치가`, `가중치를` and `가중치` are three words, and a text that asks with one does not find a note that writes only another. A user cannot mend this from outside. The one who asks does not know which form the note wrote, and the one who wrote the note cannot write every form.

## Rules

### The words of a text

A word of a text is a longest run of at least two characters that are each a letter `A` to `Z` or `a` to `z`, a digit `0` to `9`, `_`, or a Hangul syllable, U+AC00 to U+D7A3. It is taken in lower case. The words in this table are left out:

| | |
|---|---|
| Korean | `그리고` `하지만` `그런데` `그래서` `그러면` `이게` `저게` `이거` `저거` `뭐야` `있어` `없어` `해줘` `해봐` `하자` `이렇게` `저렇게` `이런` `저런` `정도` `우리` `너가` `니가` `내가` `근데` |
| English | `the` `and` `for` `with` `this` `that` `are` `was` `were` `will` `have` `has` `had` `been` `from` `not` `but` `can` `get` `got` `you` `your` `they` `them` `their` `our` `out` `off` `about` `just` `into` `what` `when` `where` `which` `than` `then` |

The cues of a text are the first 15 of its different words, ordered by how often each occurs, the most often first, and between equals by where each first occurs.

### The stem of a cue

Let t be how many Hangul syllables a cue ends with. The stem of the cue is what is left when its last min(2, t) characters are cut, or its first two characters when fewer than two would be left.

| Cue | Stem |
|---|---|
| `가중치를` | `가중` |
| `저장소가` | `저장` |
| `노트` | `노트` |
| `llmemory는` | `llmemory` |
| `links` | `links` |

A text looks for the stems of its cues, each once, in the order of the cues.

**Note.** A stem is not a root, and need not be a word. It is what is sure to stand at the start of every form of the word, as long as the ending is of one or two syllables and the rest is of two characters or more ([proof](proof/PROOF.md#1-an-ending-of-one-or-two-syllables-never-hides-a-word)).

### What is searched

Each note is searched as several entries: one that holds its title, its summary, its whole text and the retrieval terms it is found by, and one for each of its sections that holds the text from the section's heading to the next heading, of whatever level. An entry's words are what the `unicode61` tokenizer of SQLite's FTS5 makes of it with `remove_diacritics 2`.

**Note.** Those are the longest runs of letters and numbers, in one case and without diacritics. The tokenizer's tables are of an old Unicode, and it takes a character they do not know, such as a recent emoji, for a letter.

A stem is split into words the same way. A stem of one word occurs in an entry at every word that starts with it. A stem of several, which only `_` can part, occurs where the entry has those words one after another in its title, its summary, its text or its terms, the last of them starting with the stem's last. A stem of no word occurs nowhere.

A note matches a text when it is not stale and a stem occurs in one of its entries.

### The order of the match

An entry's score for a text is BM25 over the stems p that the text looks for:

```
score(e) = Σ idf(p) · f · 2.2 / (f + 1.2 · (0.25 + 0.75 · |e| / avg))
idf(p)   = ln((N - n + 0.5) / (n + 0.5)), or 0.000001 where that is not greater than 0
```

where f is how often p occurs in e, |e| is how many words e has, avg is the mean of |e| over every entry, N is how many entries there are, and n is in how many of them p occurs. Entries of stale notes are counted in N, n and avg.

A note scores what its best entry scores. The notes that match are ordered by the greater score, and between equals by the id that comes first by code point. An answer of at most k notes is the first k.

**Note.** A stem is met by at least as many entries as the word it was cut from, so its idf is not greater while there are under a million entries ([proof](proof/PROOF.md#4-cutting-never-makes-a-cue-count-for-more)). A stem that many words start with says little and is counted for little.

## Interactions

- [LLMEMORY-2](../LLMEMORY-2/SPEC.md) starts its walk from the notes this spec finds, in this order.

## Alternatives considered

- **A list of particles to cut.** It finds as much. It is a rule for each particle, an ending that is not in it hides the word as before, and which endings belong in it is never finished.
- **Cutting only when what is left is itself a word of some note.** It keeps `데이터` from being cut to `데이`. It found no more, and what a text looks for would change with every note written.
- **Looking for every beginning of a cue at once.** A long word would count once for each of its beginnings, and so for more than a short one.
- **Scoring the whole note, or adding the scores of its entries.** A note on many things then comes before the note with the one section that answers. Adding found clearly less.
- **Choosing groups of notes first, then notes inside them.** Groups by axis, by tag and by how notes are linked were tried. None found more, and by axis less. Most of the notes that are linked at all fall into two groups, so there is little to choose between, and all the notes together are few enough that nothing is saved by not looking.

## Notes

**Note.** That this chooses well is measured and not proven, on one agent's 735 notes, most of them in Korean. Its notes carry questions and aliases a language model had written for each, so each was asked with the retrieval terms left out of what is searched, to see whether its own note is among the first five. Nothing LLMemory had answered decided which these were. With whole words 63% of 329 questions found their note, and with stems 77%. Of 2325 aliases it was 57% and 67%.

**Note.** On the same agent's record of ten weeks, 598 texts were asked again and the notes read after them looked for among the first five. Whole words found 26% and stems 27%, which is no more than the comparison can tell. That agent asks in nouns and not in sentences, and what it read was partly chosen by having been shown by whole words.

**Note.** An ending of three syllables or more leaves part of itself on the stem: `저장소에서는` is cut to `저장소에` and does not meet `저장소를`. And words that are not forms of one another can share a beginning: `데이터` looks for `데이`, which `데이트` starts with. The measure counts what both cost.

**Note.** The order here is before anything a session has been reading reorders it, and which entry of a note is shown as the one that matched is not decided here. A text given as an FTS5 expression of its own is not cut into cues.
