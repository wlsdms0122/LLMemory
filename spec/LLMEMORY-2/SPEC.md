# LLMEMORY-2: Following links from several notes

Status: accepted

## Summary

A text that matches some notes also brings to mind the notes those are linked to. This spec decides which linked notes are found and in what order: a note is found at its distance from the notes it started from, nearer notes come first, and among notes at one distance the one that more of the starting notes lead to, and by stronger links, comes first.

## Motivation

[LLMEMORY-1](../LLMEMORY-1/SPEC.md) says what two notes are to each other. A text usually matches several notes, and each of them leads to others, so what one note is to several has to be decided too. Only LLMemory can decide it, since its users see the answer and not the links it was made from.

Suppose a linked note counts for its strongest link alone. Every note cited by any of the starting notes then counts 1, and they are all equal. Five starting notes together often lead to thirty or more notes by a citation, and ten are asked for, so which ten are given is decided by whatever parts equal notes and not by the links. A note that four of the five cite is given no more readily than a note that one of them cites.

Suppose a note two links away counts for the last link on the way. A note reached by a citation from a weakly linked note then counts more than the weakly linked note itself, and looking farther pushes out what was near.

## Rules

### Parameters

| Name | Symbol | Default | Range | Meaning |
|---|---|---|---|---|
| `links.sibling_rank_weight` | d | 0.3 | 0 to 1 | what a `sibling` link counts for in an order |
| `related.expand_hops` | H | 1 | 0 to 2, whole | the greatest distance at which a related note is found |
| `related.similar_limit` | M | 5 | 2 to 12, whole | how many of the notes a text matches a query for what it is related to starts from |

Setting a parameter outside its range is refused.

### Where a walk starts

A walk follows links from a list of notes, the starting notes, each named once.

| Query | Starting notes | Distance |
|---|---|---|
| what a text is related to | the first M notes the text matches, [in the order of the match](../LLMEMORY-3/SPEC.md#the-order-of-the-match) | H |
| a search asked for linked notes beside its matches | the notes the search answers with, in its order | 1 |

What a text is related to is answered with the starting notes and, beside them, the first 10 notes of the walk. A search is asked for a number of its own, which is a whole number not less than 0, and is refused otherwise.

What a text is related to may be asked with the walk held to one kind of link. It is then worked out as if the links of that kind were the only ones.

### What a pair counts for

A walk goes between two notes when the pair is [followed](../LLMEMORY-1/SPEC.md#the-weight-of-a-pair), in either direction. A followed pair counts for the greatest of these that apply:

- 1, when an asserted link other than `sibling` joins them
- d, when a `sibling` link joins them
- the weight their learned links give them, which is the [weight of the pair](../LLMEMORY-1/SPEC.md#the-weight-of-a-pair) were no asserted link there

**Note.** Splitting one note into n joins each part to the n - 1 others. The parts are related as surely as anything asserted, so they are always followed, but at a full 1 one large family would fill an answer by its size alone.

### Distance

The starting notes are at distance 0. A note is at distance k + 1 when it is at no smaller distance, it is not stale, and a followed pair joins it to a note at distance k. A stale note among the starting notes is walked from like the others.

### Activation

The activation of a starting note is 1. The activation of a note n at distance k + 1 is

```
A(n) = Σ A(m) · c(m, n)      over the notes m at distance k that a followed pair joins to n
```

where c(m, n) is what the pair counts for. The terms are added from the greatest to the least, in double precision, so equal terms give equal sums.

**Note.** This is spreading activation ([background](background/BACKGROUND.md)). A note that every starting note leads to by a citation has as much activation as there are starting notes, and a further note at the same distance that leads to it never lowers it ([proof](proof/PROOF.md#4-more-that-leads-to-a-note-never-lowers-it)).

### The order of an answer

The notes found are those at distance 1 to the distance of the walk. They are ordered by these, each deciding only between notes the ones before it leave equal:

1. the smaller distance
2. the greater activation
3. the note that a followed pair joins to the earliest note at the distance before it, in the order of the starting notes for distance 1 and in this order for the others
4. the id that comes first by code point

An answer of at most n notes is the first n in this order. Each is given with its activation.

**Note.** The order leaves one answer. From the same starting notes, looking farther only adds to its end, and asking for more linked notes does too. Neither changes what was already there ([proof](proof/PROOF.md#2-looking-farther-or-asking-for-more-only-adds-to-the-end)).

## Interactions

- [LLMEMORY-1](../LLMEMORY-1/SPEC.md) gives the kinds of link, the weight of a pair and the floor at which it is followed. The weight of a pair does not change here: siblings weigh 1, and count for less only in an order.
- [LLMEMORY-3](../LLMEMORY-3/SPEC.md) gives the notes a text matches, where a walk for a text starts, and the order they are taken in.
- [LLMEMORY-6](../LLMEMORY-6/SPEC.md) counts a pair as it is counted here when it answers which notes are near one note.

## Alternatives considered

- **The strongest link alone.** It makes every asserted link equal, so where enough notes are cited the answer is decided wholly by what parts equal notes ([proof](proof/PROOF.md#7-the-strongest-link-alone-decides-nothing-among-citations)).
- **The chance that at least one link holds,** `1 - Π(1 - c)`. It is the sum of strengths brought under 1, and is how the kinds of link between one pair are joined. An asserted link is certain, so over several notes one citation would already give 1 and four would give no more.
- **Counting an earlier starting note for more.** Each way of falling with the place needs a number of its own. On the record none did better than the order of the match used only between equals by more than the comparison could tell.
- **Dividing by how many links a note has.** This is the fan effect: a note that is linked to everything says little about any one thing. Dividing by the starting note's links or by the found note's lost much of what adding gained, except on rarely read notes, where dividing by the found note's did about as well.
- **Adding what is reached at every distance into one order.** A note two links away can be led to by dozens of notes on the way, so far notes would push out near ones by their number, without bound ([proof](proof/PROOF.md#9-why-distance-comes-first)).

## Notes

**Note.** That this order chooses well is measured and not proven. On ten weeks of one agent's record, 637 queries for what a text is related to were asked again with the links learned before each, and the notes read later in the same activity window were looked for among the first ten linked notes. The strongest link alone found 5% of them and this order 13%. Without the forty most read notes it was 3% and 5%. Notes the original answers had shown were read partly for having been shown. Without those it was 3% and 13%. About six in ten of the later reads had no followed link to any starting note, and no order could find them. It was measured when a text was matched [by stems alone](../LLMEMORY-3/SPEC.md#the-order-of-the-match).

**Note.** What it costs falls on notes that only one starting note leads to. Of the later reads that were such notes, the strongest link alone found 18% and this order 9%, since notes that several lead to now come before them. Of those that several lead to it was 10% and 56%.

**Note.** On that record, 98 answers in 100 were cut among equal notes when the strongest link decided. With this order 45 in 100 still are, after the first two rules have placed most of the ten. More rules to part them, by how many links a note has either way, did not find more.

**Note.** On that record 634 of the 637 queries found ten notes at distance 1, so a greater H would have changed at most three answers. It matters where links are few, and in a walk held to one kind.

**Note.** With H at 0 a query for what a text is related to finds no linked note. What the parameters are, and what may change them, is not decided here.

**Note.** How many notes to start from is a choice and was not compared. A search that asks for more matches starts from more notes, so its linked notes may change with that number.
