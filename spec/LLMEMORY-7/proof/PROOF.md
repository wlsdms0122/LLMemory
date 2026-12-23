# What follows from LLMEMORY-7

What [LLMEMORY-7](../SPEC.md) says of its rules, proven from them. Arithmetic is exact except in 8. The notes, the parameters, the query q and what was asked are given. Q(n) is the greatest Q(e) over the entries e of n in which a stem of q occurs, which is what n scores for q alone, and S(n) is the greatest S(e) over the same entries.

A score is a sum of terms idf(p) · f · 2.2 / (f + …). The [idf is above 0](../../LLMEMORY-3/SPEC.md#the-order-of-the-match) and f is not negative, so Q(e) ≥ 0 and B(e) ≥ 0, and Q(e) > 0 exactly where a stem of q occurs.

## 1. There is one answer, and asking for more only adds to its end

At most one query is the query before: the queries of a session are asked one after another, and it is the last of those for which the four conditions hold. So B is fixed, and with it every S(n). Notes are compared by score and then by id, and no two have one id, so the order is total. An answer of k is the first k of it, so it begins every longer one. ∎

## 2. What matches does not change

A note is ordered when q matches it, which [LLMEMORY-3](../../LLMEMORY-3/SPEC.md#what-is-searched) tells from q and the notes. The query before enters S alone, and S is given to notes that q matches. So the set of notes in the order is the same with and without it, and is empty when q matches none. Its first k are in general not the same. ∎

## 3. A note rises only by what it shares with the query before

Let B*(n) be the greatest B(e) over the entries of n in which a stem of q occurs. For each such e, Q(e) ≤ S(e) ≤ Q(e) + a · B*(n), so

```
Q(n) ≤ S(n) ≤ Q(n) + a · B*(n)
```

Let n come before m for q alone, by the greater score or by an equal one and its id. Then m comes before n in this order only if S(m) ≥ S(n), so only if

```
a · B*(m) ≥ Q(n) - Q(m)
```

If m shares no stem with the query before in an entry that q matches, B*(m) = 0 and S(m) = Q(m) ≤ Q(n) ≤ S(n). Where the two are equal the id decides, as it did. So m does not pass n. In particular notes that share nothing with the query before keep the order they had among themselves, and when none shares anything with it the order is that of q alone. ∎

The bound is of exact scores. Rounding is monotone, so it keeps S(m) ≤ S(n), and what is said of notes that share nothing holds as it stands. Of the others it can make two scores equal that are within 10⁻⁹, and the id then decides, so m can pass n when a · B*(m) is less than Q(n) - Q(m) by no more than that.

## 4. The weight says how far it reaches

At a = 0, S = Q and the order is that of q alone. S(e) is the sum over all stems p of w(p) · t(p, e), where t(p, e) is what p adds to a score of e, and w(p) is 1 for a stem of q, plus a for a stem of the query before. For the same t, a stem that only the query before looks for therefore counts at most what a stem of q does, since a ≤ 1. ∎

## 5. An answer does not lead the next

S is a function of the notes, the parameters, the stems of q and the stems of the query before. Which query that is depends on the times, the labels and the stems of what was asked. No answer, no reading and no other query is among these. So whatever had been answered before, the same two queries of the same notes give the same order.

An order made from what was shown is not so. Let notes be raised for carrying a tag, by how many of the notes given of late carry it. Raising puts more notes of that tag in the answer, which is then what was given, so the next answer raises it more. Two sessions that ask the same queries of the same notes can so be led to different orders by an answer in which they once differed. ∎

What this leaves is the caller. It reads an answer and may word its next query from it, and that is its own doing.

## 6. Asking again gives the same answer

Let q be asked at t with query before b, and asked again at t′ under the same label. Let every query of that label in between look for the stems of q or for none, let b have been asked no more than G before t′, and let the notes and the parameters be unchanged. Each query in between fails the third condition or the fourth, and so does q itself. Of the queries before t, the last to meet all four at t is b. It still meets them at t′, and no other can: one after b failed at t by its label or its stems, which have not changed, since it was asked within G of t as b was. So the query before is b both times, and both orders are the same.

Where q had no query before at t, it has none at t′: what was too old is older, and the rest failed by label or stems. ∎

Once b is more than G old, the second answer is in the order of q alone.

## 7. The order of the stems does not matter

Q(e) and B(e) are sums over sets of stems. Two queries with the same set of stems have the same Q, so a query that is passed over by its set would only have raised every note by a times what it has, and by that changed no order. ∎

Others that would do the same are not passed over: one whose further stems occur nowhere, or whose stems the tokenizer makes into the same words.

## 8. In double precision

Q(e) and B(e) are each off by a few units in the last place, and so is S(e). Rounding to nine places makes equal sums equal, unless one lies within those bits of where the rounding turns, as [LLMEMORY-3](../../LLMEMORY-3/SPEC.md#notes) says of Q. ∎

## What is not proven

That the notes raised are the ones wanted is measured, and the spec's Notes say how. That the query before counts a quarter is a choice, and so is that it is one query and that it is forgotten after G. That a session's queries are asked one after another is assumed.
