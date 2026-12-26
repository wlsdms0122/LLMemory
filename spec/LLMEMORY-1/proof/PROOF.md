# Proof

What [the spec](../SPEC.md) says of its rules, proven from them. Arithmetic is exact except in 9. Parameters stand unless a change is named.

For a time a ≥ 0, write D_a(S) = S · 2^(-a / h) for what time leaves of a strength, κ = s(ε) for the least strength that is not forgotten, K(S) = S when S ≥ κ and 0 otherwise, and R_a(S) = K(D_a(S)) for what is left. κ > 0, since ε > 0.

## 1. Working a strength out on the way changes nothing

R_b(R_a(S)) = R_(a+b)(S) for all a, b ≥ 0.

If D_a(S) ≥ κ, then R_a(S) = D_a(S), and R_b of it is K(D_b(D_a(S))) = K(D_(a+b)(S)). Otherwise R_a(S) = 0 and so the left side is 0, and D_(a+b)(S) ≤ D_a(S) < κ makes the right side 0. ∎

So what is forgotten stays forgotten: if R_a(S) = 0 then R_b(S) = 0 for every b ≥ a.

## 2. Only an exponential will do

Let D_a map strengths to strengths for each a ≥ 0, be continuous in a, never rise with a, and satisfy

1. D_0(S) = S and D_b(D_a(S)) = D_(a+b)(S): it does not matter when it is worked out.
2. D_a(S + T) = D_a(S) + D_a(T): what is left of one piece of evidence does not depend on what other evidence there is.

Then D_a(S) = S · 2^(-a / h) for some h > 0, or nothing ever fades.

Fix a. By 2, D_a is additive on [0, ∞) and its values are not negative, so it never falls as S rises, and an additive function that never falls is linear: D_a(S) = φ(a) · S. By 1, φ(0) = 1 and φ(a + b) = φ(a) · φ(b). φ is never 0, since φ(a) = φ(a / n)^n and φ(a / n) tends to φ(0) = 1. A continuous solution of this equation that is never 0 is φ(a) = e^(-λa), and λ ≥ 0 since φ does not rise. ∎

Neither condition alone is enough. S / (1 + kaS) satisfies 1 and is not an exponential, and it fades strong links faster than weak ones.

## 3. Weights

w(S) = 1 - e^(-S) rises strictly from w(0) = 0 and stays under 1, so more strength always weighs more and nothing learned weighs 1. Since e^(-(S + T)) = e^(-S) · e^(-T), adding strengths multiplies what is missing from 1: 1 - w(S + T) = (1 - w(S)) · (1 - w(T)). ∎

## 4. What one window gives

In a window of n notes each note is in n - 1 pairs, and gains (n - 1) · g / (n - 1) = g.

A pair that has nothing else is followed after it exactly when g / (n - 1) ≥ s(θ), so when n ≤ 1 + g / s(θ), and for h · log2(g / ((n - 1) · s(θ))) after the window's last event. With the defaults that is n ≤ 5, and 14.8 days when n = 2. ∎

## 5. A proposal alone weighs no more than one window

While g stands, an `assoc` strength is never more than g, which is what a window of two notes gives their pair, by 4.

A new proposal has the strength c · g ≤ g. Everything else that sets the strength keeps it at g or under when it was: proposing again and merging take the greater of two such strengths, splitting takes a share of one, renaming takes it as it is, and time only lowers it. ∎

A pair that has nothing else is followed when it is proposed exactly when c ≥ s(θ) / g, and for h · log2(c · g / s(θ)) after that. With the defaults the least such c is 0.2311, and the time is 14.8 days when c = 1 and 7.8 days when c = 0.5.

Adding strengths in a merge would break this. Two proposals of confidence 1 would together weigh what two windows give.

## 6. Merging and splitting keep the evidence, the forget floor aside

The shares of a split sum to the strength divided, though a share under κ is forgotten. The `cooccur` strengths a merge adds are the evidence of both, and D_a(S + T) = D_a(S) + D_a(T), so without the forget floor it does not matter whether the notes were merged before time passed or after. ∎

## 7. When windows are taken up does not matter

Take one record: retrievals and changes, a change being an operation, a change of a parameter, or notes read again from their files. Let time never go back. Then the answers given at any time are the same whatever times upkeep runs at, and whether it runs at all.

At a time T let u be T less the gap at T. A window is closed at T when it ended before u, or when it was closed before the gap last changed. An answer at T takes up, or counts, what is closed at T, so it is enough that the stores are alike once that has been done.

*Every window is learned once, at a fixed place among the changes.* A closed window gets no further event: an event at T or later comes after a silence longer than the gap, and a longer gap set later does not open it. So each taking-up takes the windows that closed since the last one, and windows close in the order of their ends, those with one end together, also when a shorter gap closes several at once. Whatever the times of taking up, the windows are taken in one order, only cut in different places. Every change takes up what has closed before it is made. So a window is learned after the changes made before it closed and before those made after, and which notes are there, which are `eager` and what the parameters are is what it was between those changes, which is what it is when the window closes.

*Removing what is forgotten does not matter.* Call two stores alike at T when what is left of each pair is the same in both at every time from u on. A link with nothing left at u has nothing left later, by 1, so removing it leaves a store alike. Removal waits until what closed by T has been taken up, so a gain taken up after it is dated at u or later. When the gap changes, the windows already closed are taken up first and the rest ended at the old u or later, so it is the old u that the stores are alike from until those have been taken up. Adding it to alike stores leaves them alike: where both hold the pair the sums are equal, and where one has had it removed, the other's strength was set before u, has nothing left at the gain's date, and adds nothing. A merge, a split, a proposal and a change of a parameter work strengths out at T, which is not before u, so they leave alike stores alike.

*Removing a window that has given its evidence does not matter.* Of the windows, an answer and a change use the closed ones that have not given their evidence and the open ones that may go on. One that has given it is neither: it gives it once, and a closed window gets no further event. What it gave is in the strengths and their times, and by 1 those are enough to work out every later one.

So by induction over the record, a store kept by any upkeep and one kept by none are alike at every time. ∎

A link may not be removed for having nothing left at T alone. A window still open may have ended between u and T, when the link still had something left, and its gain is added to that.

## 8. What the forget floor costs

Forgetting a strength loses less than κ, a weight less than ε. There is no such bound on what is lost over many windows. A gain under κ to a pair that has nothing is lost whole, which is so when n > 1 + g / κ: with the defaults, in windows of 60 notes or more. A pair read together twice a day for good in windows of 60 would come to weigh 0.65 if nothing were forgotten, and with the floor weighs nothing. Two such windows with one end are one gain, twice as great, and do link it.

## 9. In double precision

A strength is worked out from the one stored and never stored again for being looked at, so 7 holds to the last bit: the same operations are done on the same numbers in the same order.

3 does not: 1 - e^(-S) rounds to 1 once S is over 37.5. At the default gain a pair that is the whole of thirteen windows within a few hours reaches that, or of twelve with a proposal beside them, and then weighs what an asserted link does until time has lowered it.

## 10. Being away changes nothing that was learned

Take a record in which a is away from a reading at u to a reading at v, and a second that differs from it only in that those readings, and every one between them, find a file of a, with the priority it has at v. Let t be a time from v on, and suppose that

1. no window that opened a is closed at v that was not closed at u,
2. between u and v no operation is done to a or gives its id to a note, and no reading by id asks for a, and
3. every operation from u to t is done in both records or in neither, saying the same.

Then every link but a `reference` is the same in both at t, and weighs the same.

Before u the records are one. At u the second takes nothing from a, and the first takes only the `reference` links of a and leaves what is stored of the rest: for a learned link the strength S₀ and the time t₀ it was set at. After u a stored link is changed by a window, by an operation, by a change of a parameter, or by being removed once forgotten.

A window that is closed at v and was not at u did not open a, by 1, so it gives a pair of a nothing in either record and counts the same notes in both. One that closes after v opened the same notes in both: what was opened before u and after v is the same, and between them a was not asked for, by 2. When it closes a is a note in both or in neither. So it gives the same to every pair.

An operation, and a change of a parameter, do to a link of a that is kept what they do in the other record to one that is there. The rules make one difference, in a split with an `assoc` link to a of which the caller says nothing: in the second record that split is refused unless the note keeps some of its text, and then the link is divided in both. By 3 it is not one that was refused. Removing changes no answer, by 7.

So from v on both hold the same strengths, set at the same times, and what is left at t is R_(t - t₀)(S₀) in both, in which nothing says that a was away. ∎

So readings while a is away can be many or one, and going from one set of files to another and back leaves what was learned as it was. The `reference` links are as the texts cite after each reading. They can differ when a note that a cites was renamed meanwhile, since the text of a was not there to be rewritten, and then 3 may fail later: a deletion that such a citation refuses in one record is done in the other.

*It ends.* A learned link that gets nothing more is forgotten once h · log2(S / κ) has passed since its strength was S, whether its notes are away or not. With the defaults that is 41.1 days for one window of two notes. Reading a pair alone once a day brings its strength up to g / (1 - 2^(-1 / h)) at most, 31.8, which is forgotten after 64.9 days. ∎

Without 1 a gain is lost: a window that was open when a went and closes while it is away does not count it, and gives the other notes of the window what they gain without it.

## What is not proven

That the notes a learned link leads to are the ones needed is measured, and the spec's Notes say how. 7 assumes that nothing is dated later than it happens or before what is already recorded.
