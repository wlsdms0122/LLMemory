# Where LLMEMORY-1 comes from

What is known of human memory that [LLMEMORY-1](../SPEC.md) is modeled on, and where it parts from it. Nothing here is a rule or shows that a rule is right. That the weights choose well rests on the measurements in the spec's [Notes](../SPEC.md#notes), and the shape of the decay on its [proof](../proof/PROOF.md#2-only-an-exponential-will-do).

## What it is like

**Strength as how likely it is to be needed.** How well a person remembers something follows how often and how lately it was met, much as the odds that it will be needed again do. In a model of this the strength of a memory is a sum over the times it was met, and what each gave fades by itself ([Anderson and Schooler, 1991](https://doi.org/10.1111/j.1467-9280.1991.tb00174.x)). The strength of a learned link is such a sum, over the windows in which two notes were read together.

**What is held together becomes tied.** In SAM a few words at a time are held in a short-term store, and what ties two of them grows with the time both are in it ([Raaijmakers and Shiffrin, 1981](https://doi.org/10.1037/0033-295X.88.2.93)). An activity window stands for that store.

**What is there and cannot be reached.** People who could not recall a word often could once they were given its category, so it had been in memory and out of reach ([Tulving and Pearlstone, 1966](https://doi.org/10.1016/S0022-5371(66)80048-8)). The links of a note that is away are like this: they are kept, nothing reaches them, and the file coming back is what they wait for.

## Where it parts

- **It forgets by an exponential.** Human forgetting is closer to a power of time: it slows as a memory ages, and an exponential does not (Anderson and Schooler, 1991). Here an old strength fades as fast as a new one. A sum of powers cannot be carried on from its value alone, since it needs the date of every piece of evidence.
- **Spacing earns nothing.** A person keeps longer what was studied at intervals than what was studied for as long at one time ([Cepeda et al., 2006](https://doi.org/10.1037/0033-2909.132.3.354)). Here each reading counts by how long ago it was, and not by how far it was from the others.
- **The window has no limit.** The store of SAM holds a few words, and one pushes another out. Here any number of notes may be read in a window, and what each pair gains is less for it. How long the two were open together is not counted.
- **What is away is less than what is out of reach.** The text of such a note is not in LLMemory at all. Only what was learned of it is.
