# Fraction Game — Project Memory

> Last updated: 2026-05-27
> Read this file at the start of every session to restore full context.

---

## 1. Project Overview

A mobile puzzle game built in Godot whose core mechanic is recognising equivalent fractions. The maths IS the mechanic — not a reward gate, not a wrapper. The player matches equivalent fraction tiles by swiping a connected path, clearing them from the grid.

The broader motivation: the game is intended to genuinely improve FDP (fractions, decimals, percentages) fluency in a population with poor numeracy foundations. It should be fun first.

---

## 2. Core Mechanic

- A grid of tiles (size TBD, ~10×10 as starting point) fills the screen
- Each tile displays a fraction (e.g. 1/2, 3/6, 2/4, 1/3, 3/9...)
- The player swipes a connected path of tiles that are all equivalent to each other
- Connections are **horizontal and vertical only** — no diagonals
- Minimum chain length to clear: **TBD — 3 is the working assumption, needs playtesting** (2 felt potentially too easy)
- On clearing a chain, tiles above fall down and new tiles spawn to fill the grid
- Player loses if the grid becomes too full (overfill = game over)

---

## 3. Tile & Fraction Design

- Tiles show fractions in standard form (1/2, 2/4, 3/6, 4/8 etc.)
- Equivalent fractions are determined by reducing to lowest terms and comparing
- The distribution of fractions on the grid is a critical design problem: needs enough equivalent pairs for valid moves to always exist, but not so many obvious matches that it's trivial
- Grid must always guarantee at least one valid move (dead grid = bad)
- Fraction families to include (initial mode): halves, thirds, quarters, fifths, sixths, eighths, ninths, tenths, twelfths

### Power-up tiles
- A wildcard tile that can extend/join any chain regardless of fraction value
- May also have a secondary effect (e.g. destroy all surrounding tiles)
- Details TBD — not in first prototype

---

## 4. Game Modes

### Mode 1 — Fractions only (base game)
Tiles show fractions only. Player matches equivalent fractions.

### Mode 2 — Fractions + Percentages
Tiles may show fractions OR percentages. 1/2 tile connects to 50% tile.

### Mode 3 — Full FDP
All three forms: fractions, decimals, percentages. 1/2 = 0.5 = 50% all connectable.

Modes form a natural difficulty ladder. Start with Mode 1, unlock later modes.

---

## 5. Win / Lose Conditions

**Lose condition:** Grid becomes overfull — new tiles can no longer spawn.

**Spawn mechanic (working model):** A set number of new tiles spawn every N turns/moves.

**Win condition / structure — TBD, leading candidates:**
- Endless survival (score-based) — simplest to implement, good for first prototype
- Level structure: clear X% of tiles to pass, fractions get harder each level — probably best fit for educational goals
- Wave survival: waves of tiles with rest periods between — rewards planning over speed

**Decision deferred to playtesting.** Build the early prototype with endless/survival first, then test which feel fits best.

---

## 6. Tone & Story

Silly, lightweight story framing. Working concept:

> "Help commander, it's the fractions — they're out of control! You need to stop them or we're all doomed!"

Campy B-movie tone. The fractions are the enemy (literally). Story doesn't need to be deep — just enough to give the game a voice and make the tutorial feel natural.

The game should **look nice** despite the low art scope. Clean typography on tiles, satisfying animations for chains clearing and tiles falling. Polish over complexity.

---

## 7. Tech Stack

- **Engine:** Godot (version TBD — use latest stable)
- **Language:** GDScript (Python-like, suits William's scripting background)
- **Platform target:** Mobile (iOS and/or Android)
- **William's experience:** Very limited Godot, some prior exposure. Strong Python/scripting background.

---

## 8. Key Design Principles

1. **The maths is the mechanic** — equivalence recognition is the action, not a gate
2. **Low art scope** — tiles, text, colour, animation. No 3D, no complex environments
3. **Playtest early** — build rough, test the feel before committing to structure
4. **Fun first** — if it's not fun it won't be played, and if it's not played it won't teach anything

---

## 9. First Milestone — Prototype

Build a minimal playable prototype in Godot:
- Grid of fraction tiles (start smaller than 10×10 for testing, e.g. 6×6)
- Swipe detection along horizontal/vertical paths
- Fraction equivalence check (reduce both to lowest terms, compare)
- Chain validation (minimum length, connected path)
- Tiles clear on valid chain, tiles above fall, new tiles spawn
- No story, no power-ups, no modes — just the core loop

**Goal:** Is the core mechanic fun? Does spotting and clearing a chain feel satisfying?

---

## 10. Open Questions (resolve via playtesting / design)

- Grid size: 10×10 or smaller?
- Minimum chain length: 2 or 3?
- Spawn rate: how many tiles, how often?
- Win condition: endless, levels, or waves?
- Dead grid handling: shuffle, auto-clear, or prevent via spawn logic?
- Visual style: clean/minimal, playful/cartoon?
- Godot version to use?

---

*End of memory file.*
