# LLMEMORY-1: Links and their weights

Status: accepted

## Summary

A link joins two notes and has a weight from 0 to 1. A link is either asserted, and weighs 1 for as long as what asserts it stands, or learned, and weighs what joint reading or a caller's proposal has given it. A learned link has a strength that time halves, and the weight of two notes is what reading and proposals have left between them, added and brought under 1. This spec decides the kinds of link, what counts as evidence, and how strength and weight are computed.

## Motivation

What comes to mind beside a note is worked out over its links, so the weights decide what is found. Only LLMemory sees every read, so its users cannot keep the weights themselves.

A learned weight has to answer one question: how much have these two notes lately been needed together. Four choices decide whether it can.

The first is what counts as evidence. Notes that appear in one answer appear together because LLMemory put them there. Two notes that both match a search already share the words that matched, and a note shown because of a link would strengthen the link that showed it. Reading is the caller's choice, so notes read in one stretch of work are evidence LLMemory did not make.

The second is what time does. Suppose a link is weakened by a fixed factor each time upkeep runs. Two brains with the same notes and the same reads then differ because one ran upkeep daily and the other never. Suppose a link reaches its full weight at the first piece of evidence. A pair read together once then weighs the same as a pair read together every day.

The third is what a caller's judgment counts for. Two notes can be needed together without anybody having read them so, and then no record of use joins them. A caller can see it, by reading what the notes say, and only LLMemory can let that reach an answer. It can also be wrong, so it has to give way when use does not bear it out.

The fourth is what a missing file does. A file can be away without anybody having decided so: another branch of a repository is checked out, or a folder is synced. The note's text comes back with its file. What was learned of it is in no file, so nothing brings it back once it is dropped.

## Rules

### What a note has

These are given to every rule here. What makes them so is a user's, or another spec's. How a file says them is told in [LLMEMORY-5](../LLMEMORY-5/SPEC.md).

| Of a note | What it is |
|---|---|
| id | its name, which no other note has: one or more parts joined by `.`, each a letter `a` to `z` or a digit and then any number of those and `-` |
| text | [what its file holds after its front matter](../LLMEMORY-5/SPEC.md#what-a-file-holds), in Markdown |
| priority | `eager`, for a note read whatever the work is, or `lazy` |
| stale | whether its user has marked it as no longer holding. Nothing here marks it, and a note that another supersedes is not stale for that |
| citations | the notes whose ids its text writes as `[[id]]`, or as `` `id` `` when the id is of three characters or more before its first `.` and starts with a letter. The text is read from its start, and a backtick that ends one such id does not begin another, so `` `abc.d`efg.h` `` cites `abc.d` and not `efg.h`. The note itself is not one |

### Parameters

| Name | Symbol | Default | Range | Meaning |
|---|---|---|---|---|
| `links.half_life_days` | h | 7 | 1 to 90 | the days in which an unused strength halves |
| `links.read_gain` | g | 3 | 0.5 to 6 | the evidence one activity window gives each note read in it, and a proposal of confidence 1 its pair |
| `links.neighbor_floor` | θ | 0.5 | 0.1 to 0.95 | the least weight at which a link is followed |
| `links.forget_floor` | ε | 0.05 | 0.01 to 0.1 | the weight under which a learned link is forgotten |
| `activation.window_gap_sec` | G | 900 | 60 to 7200, whole | the longest silence inside an activity window, in seconds |

Setting a parameter outside its range is refused.

A day is 86,400 seconds. `ln` is the natural logarithm. For a weight w below 1, `s(w) = -ln(1 - w)` is the strength that weighs w.

### Kinds

| Kind | Says | Class | Direction |
|---|---|---|---|
| `reference` | the first note's text cites the second | asserted | directed |
| `promoted_to` | the second note was drawn out of the first | asserted | directed |
| `supersedes` | the first note replaces the second | asserted | directed |
| `merge_ancestor` | the first note took in the second | asserted | directed |
| `sibling` | the two were split from one note | asserted | undirected |
| `cooccur` | the two have been read together | learned | undirected |
| `assoc` | a caller proposed that the two belong together | learned | undirected |

There is at most one link of a kind between two notes, and for a directed kind at most one each way. A link never joins a note to itself, and an operation that asks for one is refused.

### Asserted links

An asserted link weighs 1. Time and use do not change it. A `reference` stands exactly while the text of the first note cites the second. The others stand once made, until an operation in [Notes that change](#notes-that-change) drops them.

| Kind | Made by |
|---|---|
| `reference` | the text that cites |
| `sibling` | splitting a note |
| `promoted_to`, `supersedes`, `merge_ancestor` | a caller who says so of two notes. A merge makes none by itself |

### Learned links

A learned link has a strength S at a time t. If its strength was last set to S₀ at t₀, then

```
S(t) = S₀ · 2^(-(t - t₀) / h)      while that is at least s(ε)
S(t) = 0                           from the moment it is less
```

Its weight is `w(t) = 1 - e^(-S(t))`. A link whose strength is 0 is no link, and nothing shows it. What is stored of it may be removed once every window closed by now has given its evidence and the strength was already 0 at G before now. Removing it then changes no answer.

**Note.** The weight is at least 0 and always less than 1, so nothing learned weighs as much as something asserted, except by rounding: at the default gain, once a pair has been the whole of thirteen windows within a few hours, or of twelve and is proposed. More strength always weighs more.

A strength is set by a gain, by a proposal, and by a merge or a split that gives the pair something. A change of any parameter sets them all: each is worked out at the time of the change by what the parameters were, which is 0 for one that is forgotten, and from then on by what they are. Setting a parameter, here or in another spec, to the value it has is no change of it.

**Note.** The strength at a time is the same whether it was worked out once or many times on the way, and, the forget floor aside, what is left of one piece of evidence does not depend on what other evidence there is. An exponential is the only continuous decay that does both ([proof](proof/PROOF.md#2-only-an-exponential-will-do)).

### Evidence from reading

An activity window is a stretch of events with no silence longer than G between one and the next. The events are the retrievals:

| Retrieval | Opens notes |
|---|---|
| a search, what a text is related to, what a note's neighbors are | none. The notes of the answer are shown |
| reading notes by id | those of the notes given that [there are to open](../LLMEMORY-5/SPEC.md#when-files-are-read), whether whole, in part or by their contents |

Events that carry the same session label are divided into windows among themselves, and so are the events that carry none. A retrieval that its caller asks not to be recorded is not an event, and nothing is kept of it. Nor is a reading by id that opens no note, or a retrieval that is refused. A window is closed once more than G has passed since its last event, and a closed window is not opened again. When G is changed, a window that is closed stays so, and one that is open goes on under the new G.

Let R be the distinct notes opened in a closed window that are still notes when the window closes and whose priority is not `eager` then. A note that was renamed is the same note, and one that was deleted and made again under its id is another. Let n be how many there are. When n is at least 2, each pair of notes in R gains

```
g / (n - 1)
```

in the strength of its `cooccur` link, dated at the window's last event. The strength at that time is worked out first and the gain is added to it. If the sum is less than s(ε), the strength is 0. A gain dated before the strength was last set, at t₀, is halved for the time between, 2^(-(t₀ - t) / h), and added to the strength at t₀. The floor is put to the sum and not to the gain. g, h and ε are what they are when the window closes.

Each closed window gives its evidence once, and windows give it in the order of their last events. Gains to one pair with the same date are one gain, their sum. Being shown in an answer without being read is not evidence. What a window held is not needed here once it has given its evidence. How long it is kept is told in [LLMEMORY-9](../LLMEMORY-9/SPEC.md#how-long-it-is-kept).

An answer given at a time counts the evidence of every window closed by then, whoever asks and whether or not the asking is recorded. The same holds of whatever changes the notes, which are an operation, a change of a parameter and a reading of the notes from their files: a window that closed before it gives its evidence before it.

**Note.** Each note is given g in all by a window, however many notes were read in it, so one long pass over many notes does not outweigh many short ones. With the defaults, a pair that is the whole of a window can be followed for about fifteen days after it, and a pair among six or more has to be read together again before it can be.

**Note.** `eager` notes are read whatever the work is, so reading them says nothing about what they were read with.

**Note.** Evidence is dated when it happened, and every change takes up what closed before it, so the weights do not depend on when upkeep runs or whether it does ([proof](proof/PROOF.md#7-when-windows-are-taken-up-does-not-matter)). When windows are taken up is left to the work, as long as no answer and no change comes before it. A window still open may date its gain as far back as G, when a link forgotten since then was still there, and that is why its removal waits.

### Proposals

A caller may propose an `assoc` link between two notes. A proposal is

| Part | Form |
|---|---|
| the pair | two different notes |
| confidence | a number c greater than 0 and at most 1, and 1 when it is not given |
| provenance | a name for where the proposal came from, or none |

and one that is not of this form is refused. The proposal's strength is

```
c · g
```

dated when it is made. That is c times what a window in which only the two notes were read gives them. A proposal that gives less than s(ε) is forgotten as it is made, and leaves what there was. Proposing the same pair again sets the strength to the greater of what is left and what the new proposal gives, dated at the new proposal, and the link keeps the provenance it had. A proposal that has been forgotten is gone, and proposing the pair then makes a new one. Proposals are withdrawn by provenance: every `assoc` link that has it is removed, and nothing that reading gave.

**Note.** While g stands, a proposal alone never weighs more than one such window, however often it is repeated or merged ([proof](proof/PROOF.md#5-a-proposal-alone-weighs-no-more-than-one-window)). With the defaults a proposal of confidence 1 is followed for about fifteen days and one of 0.5 for about eight, and one under 0.231 is not followed until reading adds to it. What keeps a pair followed after that is that its notes are read together, or that the pair is proposed again.

### The weight of a pair

What two notes are to each other is one weight. It is 1 when an asserted link joins them in either direction. Otherwise it is

```
1 - e^(-(S_cooccur + S_assoc))
```

A pair is followed when its weight is at least θ.

### Notes that change

An operation is refused when a note it names is not there, when an id it gives is not of the form of an id, and by this table:

| Operation | Refused when |
|---|---|
| rename or move a to x | x is another note |
| merge a into b | a is b |
| split a into n notes | n is less than 2, one of them is a note, a among them, two have one id, an `assoc` link is given to a note that the split does not make, or an `assoc` link is left to nobody as told below, or a retrieval term as told in [LLMEMORY-3](../LLMEMORY-3/SPEC.md#notes-that-change) |
| delete a | an asserted link leads to a, or a `sibling` link joins it to another, and the caller does not insist |

What it does is

| Operation | The notes | `cooccur` | `assoc` | `reference` | `sibling` | other asserted links |
|---|---|---|---|---|---|---|
| rename or move a to x | a is x from then on, every text that cites a is rewritten to cite x, and what a's own text writes of its id is rewritten too | go with it | go with it | stand | go with it | go with it |
| merge a into b | b stands with the text given for it, and a is no note | what is left is added to what is left between b and the other note | the greater of what is left stands, with its own provenance, and b's when they are equal | as the texts cite. A text that cited a still writes a, and cites no note | go over | go over |
| split a into n notes | the notes made, and a if it keeps some of its text | what is left is divided equally among the notes that hold the text now | below | as the texts cite | each of those notes has the ones a had, and each two of them are joined by one | stay with a, and go when it goes |
| delete a | a is no note | go | go | go | go | go |

A link that would join a note to itself is dropped.

In a split the caller may say of an `assoc` link which of the notes made it goes to. It goes to each of them whole, or to none if none is named. One of which nothing is said is divided like a `cooccur` link when a keeps some of its text. Each keeps the provenance it had. When a does not, the split is refused, and the refusal names the links.

A new note has the links its text asserts and no learned link.

### Notes that are away

A note whose file is gone when the notes are [read from their files](../LLMEMORY-5/SPEC.md#when-files-are-read) is **away**, and is no note until a reading finds a file at its place again. It is then the note it was. While it is away, what LLMemory holds of it that no file says is kept under its id:

| Of a note that is away | What becomes of it |
|---|---|
| its `reference` links, both ways | go. They are again as the texts cite when it is a note again |
| its other links | are kept, and are no links while either of their notes is away: they weigh nothing, no answer shows them and nothing is refused for them. Time halves a strength and forgets it as it does any other |
| its [retrieval terms](../LLMEMORY-3/SPEC.md#what-is-searched) | are kept, and no text matches it by them |
| what its file said | is not kept, but for what [LLMEMORY-10](../LLMEMORY-10/SPEC.md#when-a-note-was-made-and-edited) takes to tell whether it says the same when it is back |

A change made while a note is away does to a link that is kept what it does to any other: the tables above, a withdrawal by provenance and a change of a parameter reach it. In a split the caller may say where an `assoc` link with a note that is away goes, as of any other. One of which nothing is said is divided like a `cooccur` link, whether or not the note that is split keeps some of its text.

An operation is done to a note that is away only to end it, by deleting it or by merging it into another, and only while [no file is at its place](../LLMEMORY-5/SPEC.md#what-an-operation-writes). What is kept of it then goes, or goes over, by the tables above and by [LLMEMORY-3](../LLMEMORY-3/SPEC.md#notes-that-change). An operation that makes a note, or gives a note another id, under the id of a note that is away makes another note than that one: what is kept of the one that is away goes first. That a note of its id was opened stays in the record for [as long as that is kept](../LLMEMORY-9/SPEC.md#how-long-it-is-kept), whatever becomes of the note.

**Note.** Deleting is an operation, and says what was meant. A file that is gone does not.

**Note.** A note that was away weighs with every other what it would have weighed had it stayed, but for what a window gave that closed meanwhile, and what was asked or changed of it meanwhile. A learned link of one that never comes back is forgotten like any that is not used ([proof](proof/PROOF.md#10-being-away-changes-nothing-that-was-learned)). With the defaults one window of two notes is forgotten after 41 days. An asserted link and a retrieval term have no such end, and are kept until an operation ends them.

**Note.** What else an implementation records of a note for itself, such as how often it was opened, is in no file either, and is best kept with the rest.

## Interactions

- [LLMEMORY-5](../LLMEMORY-5/SPEC.md) decides when files are read, and so when a note is away and when it is back.
- [LLMEMORY-3](../LLMEMORY-3/SPEC.md) gives the retrieval terms, which are kept of a note that is away as its links are.
- [LLMEMORY-9](../LLMEMORY-9/SPEC.md) says what is kept of a retrieval beyond what is needed here.

## Alternatives considered

- **Being shown together as evidence.** The answer would feed what it was made from: a link that shows a note would be strengthened by having shown it, and a pair that only shares words would be linked for sharing them. Structure would follow LLMemory's answers and not use.
- **Weakening links at each run of upkeep.** The weights would depend on how often upkeep ran, which is not use.
- **A clock that counts windows and not days.** A brain left alone would forget nothing, which suits structure following use. It needs a count kept beside the time of every event, and on the record the defaults were chosen by it did no better.
- **Links from shared tags when a note is made.** Shared tags say what two notes are about and not that they were needed together, and they can be worked out at any time from the notes, so storing them as something learned would keep one fact in two places.
- **Holding a proposal under θ until its notes are read together.** A caller's judgment would then never reach an answer by itself. A pair that is read together is linked by that alone, and a pair that nobody thinks to read together is what a proposal is for.
- **Taking a proposal for an asserted link.** It would never end, and nothing in how the notes are used could tell a wrong one from a right one. A caller who is sure can cite the note in the text.
- **Strengthening a proposal by a factor.** A factor leaves a strength of 0 at 0 and makes the gain depend on the order the evidence came in. Adding does neither, and keeps what reading gave apart from what was proposed.
- **Taking a note whose file is gone for deleted.** What is learned would then depend on whether a reading happened to be done while the file was away, which is not use, and no file gives it back.
- **Keeping what was learned of a note that is away for a set time.** The forget floor already ends every learned link by how strong it was, so a time of its own would be a second rule for one thing.
- **Showing that something is linked to a note that is away.** There is nothing to open, so the answer would cost its reader a line and lead nowhere.
- **A cap in place of the exponential.** Once a sum reaches its cap, more evidence changes nothing, and pairs of very different use weigh the same.

## Notes

**Note.** That these rules choose well is measured and not proven. They were compared on one agent's record of use, ten weeks of it, by predicting the next note read in a window from the links learned before the window, among ten candidates. Links learned from being shown together did no better than asserted links alone. The rules here did better, also on the reads left after the forty most read notes were taken out, where they found about a quarter more. On those reads the gain went away when strengths did not decay. Half-lives from three days to fourteen, and gains from 2 to 4, did about as well as each other, so the defaults are a choice within a range and not an optimum. The record came from a brain whose answers were made by other rules, which favours those rules.

**Note.** That following a proposal at once finds more of what is needed is measured, and is not settled. One model named for each of 733 notes up to five that work on it would also need, and what 40 moments of one agent's work had asked was asked again, always for what the text is related to. Followed at once with the weight that a confidence of 1 gives, those links put 2.3 in 100 more of the needed notes in the answers (95% from 0.0 to 6.5), in answers as long as before. Needed were the notes without which the same model went wrong. By two gradings that models made by reading the notes it was 5.7 (1.9 to 9.7) and 4.1 (1.5 to 7.2) more. As many links between notes that share words did better by the first, mostly for one note, and worse by the other two. The proposals that the brain had, held under θ, changed no answer.

**Note.** Forgetting has a cost that repeats. A pair that is only ever read among sixty notes or more, in one window at a time, gains less than the forget floor each time and is never linked, though without that floor reading it among sixty twice a day would come to weigh 0.65 ([proof](proof/PROOF.md#8-what-the-forget-floor-costs)).

**Note.** Four things here have no case: reading a note in part or by its contents opens it as reading it whole does, a new note has no learned link, an answer counts what closed before it though nothing took it up, and a note that is made by itself under the id of one that is away has nothing that was kept of that. An implementation holds these by tests of its own. So it does that an unrecorded retrieval leaves nothing, of which the case not-recorded holds only what follows for the weights.

**Note.** A new note has no learned link until it has been read beside another or a link to it is proposed. Until then only its words, its tags, its entities and its citations lead to it.

**Note.** Strength that use adds to and time takes away has the shape that models of human memory give it ([background](background/BACKGROUND.md)). The decay parts from them, for the reason [proven](proof/PROOF.md#2-only-an-exponential-will-do).
