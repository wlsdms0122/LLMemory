# LLMEMORY-1: Links and their weights

Status: draft

## Summary

A link joins two notes and has a weight from 0 to 1. A link is either asserted, and weighs 1 for as long as what asserts it stands, or learned, and weighs what the record of use has earned it. A learned link has a strength that joint reading adds to and time halves, and its weight is that strength brought under 1. This spec decides the kinds of link, what counts as evidence, and how strength and weight are computed.

## Motivation

What comes to mind beside a note is worked out over its links, so the weights decide what is found. Only LLMemory sees every read, so its users cannot keep the weights themselves.

A learned weight has to answer one question: how much have these two notes lately been needed together. Two choices decide whether it can.

The first is what counts as evidence. Notes that appear in one answer appear together because LLMemory put them there. Two notes that both match a search already share the words that matched, and a note shown because of a link would strengthen the link that showed it. Reading is the caller's choice, so notes read in one stretch of work are evidence LLMemory did not make.

The second is what time does. Suppose a link is weakened by a fixed factor each time upkeep runs. Two brains with the same notes and the same reads then differ because one ran upkeep daily and the other never. Suppose a link reaches its full weight at the first piece of evidence. A pair read together once then weighs the same as a pair read together every day.

## Rules

### Parameters

| Name | Symbol | Default | Range | Meaning |
|---|---|---|---|---|
| `links.half_life_days` | h | 7 | 1 to 90 | the days in which an unused strength halves |
| `links.read_gain` | g | 3 | 0.5 to 6 | the evidence one activity window gives each note read in it |
| `links.neighbor_floor` | θ | 0.5 | 0.1 to 0.95 | the least weight at which a link is followed |
| `links.proposed_initial_weight` | p | 0.35 | 0.1 to 0.6 | the weight a proposal of no confidence would begin at |
| `links.forget_floor` | ε | 0.05 | 0.01 to 0.1 | the weight under which a learned link is forgotten |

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

There is at most one link of a kind between two notes, and for a directed kind at most one each way. A link never joins a note to itself.

### Asserted links

An asserted link weighs 1. Time and use do not change it. It stands until what asserts it is withdrawn: a `reference` when the citing text no longer cites the note, and any asserted link when either note is deleted.

### Learned links

A learned link has a strength S at a time t. If its strength was last set to S₀ at t₀, then

```
S(t) = S₀ · 2^(-(t - t₀) / h)      while that is at least s(ε)
S(t) = 0                           from the moment it is less
```

Its weight is `w(t) = 1 - e^(-S(t))`. A link whose strength is 0 is no link: nothing shows it, and removing what is stored of it changes no answer.

**Note.** The weight is at least 0 and always less than 1, so nothing learned weighs as much as something asserted, except by rounding once a pair has been the whole of thirteen windows within a few hours. More evidence always weighs more, so how often a pair is read together can be told from its weight.

When a parameter is changed, every strength is worked out at the time of the change by what the parameters were, and from then on by what they are.

**Note.** The strength at a time is the same whether it was worked out once or many times on the way, and what is left of one piece of evidence does not depend on what other evidence there is. An exponential is the only continuous decay that does both ([proof](proof/PROOF.md#2-only-an-exponential-will-do)).

### Evidence from reading

An activity window is a stretch of reads and searches with no gap longer than `activation.window_gap_sec`. Events that carry the same session label are divided into windows among themselves, and so are the events that carry none. It is closed once that gap has passed since its last event, and a closed window is not opened again.

Let R be the distinct notes opened by id in a closed window, whether read whole, in part or by their contents, that are still notes when the window closes and whose priority is not `eager` then. A note that was renamed is the same note. Let n be how many there are. When n is at least 2, each pair of notes in R gains

```
g / (n - 1)
```

in the strength of its `cooccur` link, dated at the window's last event. The strength at that time is worked out first and the gain is added to it. If the sum is less than s(ε), the strength is 0. A gain dated before the strength was last set counts for what is left of it at that later time.

Each closed window gives its evidence once, and windows give it in the order of their last events. Gains to one pair with the same date are one gain, their sum. Being shown in an answer without being read is not evidence.

The windows that have closed are taken up whenever a retrieval is recorded, whenever upkeep runs, and before anything about the notes is changed: before an operation, a change of a parameter, and a reading of the notes from their files. A retrieval that its caller asks not to be recorded is an event of no window, and nothing else of it is kept.

**Note.** Each note gains g in all from a window, however many notes were read in it, so one long pass over many notes does not outweigh many short ones. With the defaults, a pair that is the whole of a window can be followed for about fifteen days after it, and a pair among six or more has to be read together again before it can be.

**Note.** `eager` notes are read whatever the work is, so reading them says nothing about what they were read with.

**Note.** Evidence is dated when it happened, and every change takes up what closed before it, so the weights do not depend on when upkeep runs or whether it does ([proof](proof/PROOF.md#7-when-windows-are-taken-up-does-not-matter)). A window still open may date its gain before now, so what is stored of a forgotten link can be removed only once it had nothing left a gap ago.

### Proposals

A caller may propose an `assoc` link between two notes, with a confidence c greater than 0 and at most 1, taken as 1 when it is not given. The proposal's strength is

```
s(p + (θ - p) · c · 0.9)      when p is less than θ
s(0.9 · θ)                    otherwise
```

dated when it is made. Proposing the same pair again sets the strength to the greater of what is left and what the new proposal gives, dated at the new proposal. Withdrawing a proposal removes the `assoc` link and nothing else.

**Note.** A proposal alone always weighs less than θ, so it is never followed on its caller's word, however often it is repeated or merged ([proof](proof/PROOF.md#5-a-proposal-alone-is-never-followed)). Reading the pair together adds to it, so a good proposal needs less evidence to be followed than none.

### The weight of a pair

What two notes are to each other is one weight. It is 1 when an asserted link joins them in either direction. Otherwise it is

```
1 - e^(-(S_cooccur + S_assoc))
```

A pair is followed when its weight is at least θ.

### Notes that change

- **Renamed or moved:** a note's links go with it.
- **Merged:** each learned strength of the note merged away is worked out at the time of the merge. A `cooccur` strength is added to the one between the surviving note and the same other note. Of two `assoc` strengths the greater stands. Asserted links go over as they are, except `reference`, which follows the citing text. A link that would join the surviving note to itself is dropped.
- **Split:** the notes that hold the text afterwards are the notes made and the one split, if it keeps some. Each two of them are joined by `sibling`, and each has the `sibling` links the split note had. A learned strength of the split note is worked out at the time of the split and divided equally among them. The caller may instead say which of the notes made an `assoc` link goes to, and then it goes there whole. The other asserted links stay with the split note, and go when it goes.
- **Deleted:** its links go with it.

A new note has the links its text asserts and no learned link.

## Interactions

This is the first spec, so there is nothing yet for it to meet.

## Alternatives considered

- **Being shown together as evidence.** The answer would feed what it was made from: a link that shows a note would be strengthened by having shown it, and a pair that only shares words would be linked for sharing them. Structure would follow LLMemory's answers and not use.
- **Weakening links at each run of upkeep.** The weights would depend on how often upkeep ran, which is not use.
- **A clock that counts windows and not days.** A brain left alone would forget nothing, which suits structure following use. It needs a count kept beside the time of every event, and on the record the defaults were chosen by it did no better.
- **Links from shared tags when a note is made.** Shared tags say what two notes are about and not that they were needed together, and they can be worked out at any time from the notes, so storing them as something learned would keep one fact in two places.
- **Strengthening a proposal by a factor.** A factor leaves a strength of 0 at 0 and makes the gain depend on the order the evidence came in. Adding does neither, and keeps what reading gave apart from what was proposed.
- **A cap in place of the exponential.** Once a sum reaches its cap, more evidence changes nothing, and pairs of very different use weigh the same.

## Notes

**Note.** That these rules choose well is measured and not proven. They were compared on one agent's record of use, ten weeks of it, by predicting the next note read in a window from the links learned before the window, among ten candidates. Links learned from being shown together did no better than asserted links alone. The rules here did better, also on the reads left after the forty most read notes were taken out, where they found about a quarter more. On those reads the gain went away when strengths did not decay. Half-lives from three days to fourteen, and gains from 2 to 4, did about as well as each other, so the defaults are a choice within a range and not an optimum. The record came from a brain whose answers were made by other rules, which favours those rules.

**Note.** Forgetting has a cost that repeats. A pair that is only ever read among sixty notes or more gains less than what is forgotten each time, and is never linked, though without the forget floor reading it so twice a day would come to weigh 0.65 ([proof](proof/PROOF.md#8-what-the-forget-floor-costs)).

**Note.** A new note has no learned link until it has been read beside another. Until then only its words, its tags and its citations lead to it.
