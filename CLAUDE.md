# Fraction Game — Project Memory

> Last updated: 2026-05-29 (session 2)
> Read this file at the start of every session to restore full context.

---

## 1. Project Overview

A mobile puzzle game built in Godot whose core mechanic is recognising equivalent fractions. The maths IS the mechanic — not a reward gate, not a wrapper. The player matches equivalent fraction tiles by swiping a connected path, clearing them from the grid.

The broader motivation: the game is intended to genuinely improve FDP (fractions, decimals, percentages) fluency in a population with poor numeracy foundations. It should be fun first.

---

## 2. Core Mechanic — CONFIRMED THROUGH PLAYTESTING

- Grid of 7×12 tiles (portrait orientation, 393×852 viewport)
- Each tile displays a fraction (e.g. 1/2, 3/6, 2/4...)
- Player swipes a connected path of tiles that are all equivalent to each other
- Connections are **horizontal and vertical only** — no diagonals
- **Minimum chain length: 3** — confirmed correct through playtesting (2 was too easy)
- Chain only begins when player starts moving, not on touch-down (prevents hovering to cheat)
- On clearing a chain, tiles above fall down (gravity), no immediate replacement
- **Every 5 turns**, a wave of 20–30 new tiles spawns from above into empty cells
- **Game over** when grid reaches 84 tiles and a new tile cannot be placed
- Shuffle button available (3 per game, costs 1 turn each)

---

## 3. Fraction Families — FINALISED

Five active families, weighted by spawn probability. Equivalence checked via cross-multiplication (n1×d2 == n2×d1), no GCD needed.

| Family | Display forms | Spawn weight |
|---|---|---|
| 1/2 | 1/2, 2/4, 3/6, 4/8, 5/10, 6/12 | 40% |
| 1/3 | 1/3, 2/6, 3/9, 4/12 | 20% |
| 2/3 | 2/3, 4/6, 6/9, 8/12 | 20% |
| 1/4 | 1/4, 2/8, 3/12 | 10% |
| 3/4 | 3/4, 6/8, 9/12 | 10% |

**Trap fractions** (non-equivalent obstacle tiles, share denominators with active families to create confusion):
`2/5, 3/5, 4/5, 1/5, 1/6, 5/6, 3/7, 5/8, 7/8, 4/9, 5/9`

**Tile spawn rates:**
- Initial grid: 2% power-up, 5% trap, 93% fraction (weighted by family)
- Wave spawns: 5% power-up, 8% trap, 87% fraction (weighted by family)

**Guaranteed power-up**: one power-up is force-spawned every 20 tiles added regardless of the 5% roll. Counter resets on any power-up appearance.

---

## 4. Power-up Tiles — IMPLEMENTED

Power-up tiles act as wildcards (join any chain regardless of family) AND trigger an effect when cleared. Effect only fires if the tile immediately before or after it in the drag chain shares the same colour as the power-up tile.

| Type | Spawn weight | Effect |
|---|---|---|
| Bomb | 40% | Destroys all tiles in a 3×3 area. Destroyed tiles score points but don't count toward colour multiplier. |
| Stall | 30% | Delays next wave by 1 turn. Wave countdown updates visually. |
| Colour Blast | 20% | Repaints all tiles within Manhattan distance 2 (diamond shape, 13 tiles) to a randomly selected colour. |
| Family Swap | 10% | Player picks a family on the grid, then a target family. All tiles of the first convert to the second. |

---

## 5. Scoring System — IMPLEMENTED

- Base: 10 points per tile cleared in a chain (3 tiles = 10pts, 4 = 20pts, 5 = 30pts etc.)
- **Colour multiplier**: find the modal colour among the chain's tiles. Count how many tiles share that colour. Multiplier = 1 + (matching count - 1) × 0.5. So 2 matching = ×1.5, 3 = ×2, 4 = ×2.5 etc.
- Multiplier displayed briefly on screen when triggered ("×2!")
- Bomb-destroyed tiles score base points but don't factor into colour multiplier

---

## 6. Grid Seeding Algorithm — VALIDATED

Simulation-validated (50,000 moves tested). Full spec in `fraction-distribution-spec.md`.

- Pick active families weighted by spawn rates
- For each family plant a guaranteed 3-tile connected seed chain via random walk
- Scatter extra tiles avoiding placing identical display strings adjacent to each other
- Fill remainder with trap fractions and power-up tiles per spawn rates
- If no valid chain exists post-spawn: trigger shuffle (redistribute tiles, guarantee chains)
- Expected shuffle rate: ~0.3–0.6% of moves

---

## 7. Tone & Story — DIRECTION SET, NOT YET BUILT

Campy B-movie tone. The fractions are the enemy — literally.

> "Help commander, it's the fractions — they're out of control! You need to stop them or we're all doomed!"

Visual style: **playful and characterful**, not clean/minimal. Think a world at war against fraction enemies. Fraction tiles are the villains. The player is a commander destroying them.

Art approach:
- **Stable Diffusion** (William has experience): background art, character illustrations, B-movie splash screens, game over screens, tile border textures
- **Claude Design** (see section 11): UI layout, HUD design, menus, screen mockups
- **Claude Code**: implement assets into Godot

---

## 8. Tech Stack — CONFIRMED

- **Engine:** Godot 4.6.3
- **Language:** GDScript
- **Platform target:** Android (primary), iOS (later)
- **Viewport:** 393×852 (portrait, iPhone 15 proportions)
- **Stretch mode:** canvas_items, aspect expand
- **Repository:** https://github.com/hudsonw88-lab/fraction-game
- **William's experience:** Limited Godot, strong Python/scripting background

---

## 9. Development Status — WHERE WE ARE NOW

### Completed ✓
- 7×12 portrait grid rendering
- Fraction data model (family, display, num, den, is_filler)
- Touch input (InputEventScreenTouch / InputEventScreenDrag)
- Drag chain selection with equivalence filtering
- Chain validation (min 3, orthogonal only, no backtrack cheating)
- Clear → gravity → wave spawn loop
- Fall and spawn animations (tween-based)
- Score system with colour multiplier
- Wave spawn system (every 5 turns, 20–30 tiles)
- Wave countdown indicator
- All four power-up tile types (Bomb, Stall, Colour Blast, Family Swap)
- Power-up activation via colour match
- Guaranteed power-up counter (every 20 tiles)
- Shuffle button (3 per game, costs 1 turn)
- Android export and tested on physical device
- Git repository set up and pushed to GitHub
- Cluster prevention (no identical display strings adjacent)
- **Colourblind-safe tile palette** (Paul Tol bright: blue/cyan/teal/orange/red)
- **Power-up icons** — procedurally drawn geometric icons in GDScript (bomb circle+fuse, snowflake, sunburst, double-arrow). Replaced emoji which didn't render on Android.
- **Main menu scene** (MainMenu.tscn / MainMenu.gd) — background image (res://assets/fractions_game_menu_393x852.png), chalkboard HIGH SCORE + LAST SCORE display, transparent Play/Exit buttons overlaid on art
- **Save system** — user://save.json stores `high_score` and `last_score`. Written on game over and Give Up; Restart skips save. Read by main menu on launch.
- **In-game pause menu** — "..." circular button top-right of HUD. Overlay with Restart (no save), Give Up (saves + shows game over screen), Exit (quit). Uses PROCESS_MODE_ALWAYS so buttons work while tree is paused.
- **Game over screen** — Play Again (reload, no save) and Main Menu buttons below score label
- **Animated overflow game-over sequence** — when a wave can't fit: fills remaining empty cells normally, then rains excess tiles from random positions above the grid with rotation/drift, grid compresses and bounces, overflow tiles fall off bottom with fade, then game over screen appears
- **Tile visual polish** — 3D pill appearance: GradientTexture2D shine overlay (white→transparent at midpoint), 2px dark bottom border on base StyleBoxFlat, coloured 4px border preserved on power-up tiles
- **Diagonal fraction label layout** — numerator top-left (pos 5,4), "/" centred, denominator bottom-right (estimated width). All #F0EED0 with dark outline. Named nodes ("numerator", "slash", "denominator") used by _apply_family_swap via get_node().
- **Multiplier label** — yellow text, 8px black outline, on CanvasLayer layer 10 (always above tiles). Holds 1.2s then fades 0.8s. Sub-label beneath shows pun: NICE / GREAT WORK / NUMERATED! / TOTAL DENOMINATION!
- **TOP_BAR_H** increased from 40 to 56px

### Tile node structure (critical — do not break)
Every non-wildcard tile Panel has these children in order:
- **child 0**: shine `TextureRect` (GradientTexture2D, MOUSE_FILTER_IGNORE)
- **child 1**: numerator `Label` (name = "numerator")
- **child 2**: slash `Label` (name = "slash")
- **child 3**: denominator `Label` (name = "denominator")

`data["style"]` always points to the base `StyleBoxFlat` — all colour mutation code (highlight, colour blast, family swap glow) uses this reference. Do not change what data["style"] points to.

Wildcard (power-up) tiles: child 0 = shine, child 1+ = geometric icon nodes from `_add_powerup_icon`.

`_apply_family_swap` updates labels via `get_node("numerator")` and `get_node("denominator")` — not by index.

### Next up
Core loop and visual foundation are solid. Priorities:
- Character/narrative art (Stable Diffusion): background battlefield, commander, tile villain faces
- Sound effects and music
- Tutorial / onboarding flow
- Difficulty scaling within a session

---

## 10. Open Questions

- Win condition: endless survival confirmed for prototype. Level structure (clear X% to pass) probably best fit for educational goals long-term — defer to after art pass.
- Minimum chain of 2 as a lower-scoring option? Raised during playtesting, deferred.
- Fraction display: currently diagonal layout (num top-left, / centre, den bottom-right) — resolved for now, but could revisit if playtesting finds it confusing.
- Future modes: Mode 2 (fractions + percentages), Mode 3 (full FDP) — not started.
- Difficulty scaling over time within a session?
- Tutorial / onboarding? (needed before wider release)
- "Exit to menu" vs "quit app" in pause menu — currently Exit quits the app. Worth playtesting whether players expect it to go to menu instead.

---

## 11. Visual Design Pipeline — NEXT PHASE

### Claude Design (claude.ai/design)
Launched April 2026 by Anthropic Labs, powered by Claude Opus. Use it for:
- HUD layout (score, wave counter, shuffle button placement)
- Game over screen design
- Menu and splash screen mockups
- Tile frame and border design
- Overall UI style guide

Key feature: when a design is ready, Claude Design packages a handoff bundle that can be passed directly to Claude Code to implement in Godot. Workflow: design in Claude Design → hand off to Claude Code → implement in Godot.

Available to Claude Pro, Max, Team and Enterprise subscribers.

### Stable Diffusion (William's tool)
Use for:
- Background art (fraction battlefield scene)
- Character art (commander character, fraction villain faces)
- Splash screen and game over illustrations
- Tile texture overlays and border art

### What NOT to use Claude Design for
Godot-ready sprite assets need to come from Stable Diffusion or be built in code. Claude Design is for UI layout and screen design, not game sprites.

---

## 12. Key Design Principles

1. **The maths is the mechanic** — equivalence recognition is the action, not a gate
2. **Fun first** — if it's not fun it won't be played, and if it's not played it won't teach anything
3. **Playtest before committing** — core loop playtested on device before adding features
4. **Polish over complexity** — satisfying animations and visual clarity matter more than more mechanics
5. **Colour is strategy, not hint** — tile colours are random, never indicate family. Colour matching is a bonus layer for multipliers only.

---

*End of memory file.*
