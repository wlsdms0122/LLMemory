# What follows from LLMEMORY-6

What [LLMEMORY-6](../SPEC.md) says of its rules, proven from them. Arithmetic is exact except in 6. The notes, their links at the time asked and the parameters are given.

## 1. There is one answer, and asking for more only adds to its end

T is fixed by the order of a match, which is [one order](../../LLMEMORY-3/SPEC.md#the-order-of-the-match), E by two sets of texts and L by one pair. So every score is fixed. Neighbors are compared by score and then by id, and no two notes have one id, so the order is total. An answer of k is the first k of it, so it begins every longer one. ∎

## 2. Each part is from 0 to 1

T is 0 or (30 - j) / 30 with 0 ≤ j < 30. E is the size of a set over the size of one that contains it. L is 0 or what a followed pair counts for, which is 1, a sibling's d or a learned weight, each from 0 to 1. So a score is from 0 to 3, and raising one part of a note while the others stand never lowers it in the order. ∎

## 3. A link says nothing of another note

L(n) is a function of the links between a and n alone. T and E read no links, though a citation is also words in a text. So when a link between a and m changes and no text does, no score but m's changes, and of the other neighbors none passes another.

Time alone therefore raises nothing. While no window closes and nothing is proposed or changed, each learned strength does not grow ([LLMEMORY-1](../../LLMEMORY-1/SPEC.md#learned-links)), so no L(n) does, and no S(n).

Dividing by the greatest c among a's links does neither. Let a have a learned link that counts c₁ and a sibling that counts d, with c₁ > d > 0. The sibling then counts d / c₁, and 1 once the learned link is forgotten, so it rises by time alone. And a note with one link has a neighbor that counts 1 for every c₁ > 0. ∎

## 4. Words alone do not pass a citation

Let m be joined to a by an asserted link other than `sibling`. Then L(m) = 1 and S(m) ≥ 1. Let n share only words with a. Then S(n) = T(n) ≤ 1, and T(n) = 1 only at place 0. So S(n) ≤ S(m), with equality only when n is the best match and m has nothing but its link. Then the id decides.

It is not so of a sibling or of a learned link, which count less than 1. At the default d of 0.3 a note at any of the first 21 places comes before a sibling that shares nothing else, since (30 - 20) / 30 > 0.3 and at place 21 it is 0.3, where the id decides. ∎

## 5. A note that matches worse changes no better one

T(n) depends on j alone, which is how many notes other than a come before n. A note that comes after n in the match is not counted in j. A note that comes before it takes 1 / 30 from it, or what was left. If a place were divided by the number m of notes that match, for m under 30, then T(n) = 1 - j / m would grow with every note added after n, for every n but the best. ∎

This is of the order of the match. A new note also changes how rare each word is, and by that can change the order itself.

## 6. In double precision

Each part is off by at most a few units of 2^(-53), and so is their sum, which is at most 3. Rounding to nine places makes equal sums equal, unless one lies within those bits of where the rounding turns. ∎

## What is not proven

That the first neighbors are the ones needed is measured, and the spec's Notes say how. That the three parts count alike, and that 30 places count, are choices.
