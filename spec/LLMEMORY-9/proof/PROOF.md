# Proof

G is the gap of an activity window, at most 7,200 seconds, and K is at least 30 days.

## 1. What is past changes no answer

Let a retrieval r be past at a time T: the last event of its window was at e, and T - e is more than K. As K is greater than G, the window has closed.

Three rules look at the record.

- *Learning links* takes each closed window once. An answer or a change at T counts the evidence of every window closed by then, so it takes r's window up first if nothing has. From then on what the window gave is in the strengths and their times, which are enough for every later one ([LLMEMORY-1](../../LLMEMORY-1/proof/PROOF.md#7-when-windows-are-taken-up-does-not-matter)). r is removed only after that.
- *The question before* one that is asked at T was asked at T - G or later. r was made at e or before, and e is less than T - K, which is less than T - G. So r is not the question before.
- *Holding a note back* looks at openings at T - G or later, and r is none by the same count.

G may be raised at T, to 7,200 seconds at most, which is still less than K. So no answer at T or later depends on r, whether r is stored or not. ∎

A retrieval that is removed is past at every later time unless K is made greater. Then the record would have held r and does not. The three rules above still do not ask for it, so that is seen by whoever reads the record and by no answer.

## 2. Strengths do not hold the record

Take two notes a and b, the default gain 3 and a half-life of 7 days.

- In the first record, one window at day 0 opens a and b alone. It gives the pair 3, and at day 7 there is 3 · 2^(-1) = 1.5 left.
- In the second, one window at day 7 opens a, b and a third note. It gives each pair 3 / 2 = 1.5.

At day 7 the pair a and b has the strength 1.5 in both, set to the same value from then on. Had the half-life been 14 days, the first would leave 3 · 2^(-1/2), which is about 2.12, and the second 1.5. So no function of the strength gives what another half-life would have made of the record, and the same holds of any rule that tells the two records apart. ∎
