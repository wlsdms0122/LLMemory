# What follows from LLMEMORY-2

What [LLMEMORY-2](../SPEC.md) says of its rules, proven from them. Arithmetic is exact except in 6. c(m, n) is what a followed pair counts for, which is from 0 to 1.

## 1. There is one answer

Distances are fixed by the starting notes, the followed pairs and which notes are stale. The activation at distance k + 1 is fixed by those at k, so by induction every activation is. The four rules compare notes by distance, activation, place and id. No two notes have one id, so of any two notes exactly one comes first, and the order is total. ∎

## 2. Looking farther or asking for more only adds to the end

Let the starting notes stand. Distance is the first rule, so the notes at distance 1 to k come before all others, and their order is fixed by distances up to k alone. An answer that looks as far as k + 1 therefore begins with the whole answer that looks as far as k. An answer of n notes is the first n of one order, so it begins every longer one. ∎

## 3. Activation is a sum over the shortest ways

A(n) is the sum, over every shortest way from a starting note to n through followed pairs and notes that are not stale, of the product of what its pairs count for.

At distance 1 a shortest way is one pair, and the sum is the rule. A shortest way to n at distance k + 1 is a shortest way to some m at distance k and then the pair (m, n). Grouping the ways by m gives Σ (sum over the ways to m) · c(m, n) = Σ A(m) · c(m, n). ∎

## 4. More that leads to a note never lowers it

If another note at distance k comes to lead to n at distance k + 1, one term that is not negative is added to A(n). So a further starting note never lowers the activation of a note at distance 1, unless it is that note.

This is not so farther out. Let a lead to b and c, and both to n. From a, n is at distance 2 with activation 2. From a and b, n is at distance 1 with activation 1. It is nearer, and so no later in the order than any note at distance 2, but its activation is less. ∎

## 5. The order of the starting notes only parts equals

Neither distance nor activation reads the order of the starting notes. Only the third rule does. ∎

## 6. In double precision

Terms are added from the greatest to the least, so notes with the same terms are given the same sequence of additions and the same sum. For j terms that are not negative the sum is off by at most about (j - 1) · 2^(-53) of itself, so two notes are in the right order whenever their activations differ by more than the errors of both together. That is of the addition alone: each term is itself rounded, and at distance 2 is made from a rounded activation. At distance 1 over asserted links other than `sibling` every sum is a whole number and exact. ∎

## 7. The strongest link alone decides nothing among citations

Let a note count for the greatest c that leads to it. Every note that an asserted link other than `sibling` leads to then counts 1, and nothing counts more. When there are n such notes or more, an answer of n notes holds only notes that count 1, and which of them is decided wholly by what parts equals. ∎

## 8. Why the sum

Let f join what leads to a note into one number, with f of one term being that term, and f of two groups together being the sum of f over each, so that what one starting note adds does not depend on the others. Then by induction over the terms f is the sum.

`1 - Π(1 - c)` does not do this. When one c is 1 it is 1, whatever the others are, so it parts no two notes that are each cited once or more. ∎

## 9. Why distance comes first

No bound on what is near bounds what is far. From one starting note that leads to B notes which all lead to n by citations, every note at distance 1 has activation 1 and n has B. In one order by activation, n would come before all of them for being led to by them. ∎

## What is not proven

That the first notes are the ones needed is measured, and the spec's Notes say how. It would follow under three assumptions: before the links are looked at every note is as likely to be needed, the starting notes' links are independent evidence of it, and a link that counts for c multiplies the odds by e^(λc) for one λ > 0 while a missing link says the same of every note. Then the odds of a note at distance 1 are a constant times e^(λA(n)), the order by activation is the order by probability, and no other order of the same notes finds more of the needed ones among its first n on average. The first assumption is false on the record the spec names, where some notes are read far more than others, so this says what the rule is an approximation of and not that it is best.
