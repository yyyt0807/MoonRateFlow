# Periodic dataflow

A graph describes a pipeline whose actors consume and produce known numbers of tokens in a repeating cycle.

## Language

**Actor**:
A unit of computation with a fixed sequence of firing phases.

**Phase**:
One position in an actor's repeating cycle, with prescribed consumption and production.

**Channel**:
A single-producer, single-consumer FIFO carrying tokens between actors.

**Delay tokens**:
The ordered initial contents of a channel before the first firing.
_Avoid_: Timer, startup callback.

**Repetition vector**:
The primitive positive count of complete phase cycles per actor, normalized independently for each connected component.

**Period**:
An ordered sequence of firings realizing the repetition vector and restoring the initial occupancy and all phase positions.

**Capacity**:
The maximum number of committed tokens a channel may contain. Consumption precedes production within a firing, including on self-loops.

**Plan**:
A checked period with witnessed high-water marks for its channels.
