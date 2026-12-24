# Flip 7 module — design

Status: **v1 implemented** (approved 2026-12-23; built on branch `modules/flip7`; plan in `docs/superpowers/plans/2026-12-23-flip7.md`). Mockup of the
round sheet: [`flip7-mockups.html`](flip7-mockups.html) (option B was chosen). **v2** (same day, after
Nathan's first games and an independent Opus review) changes the round sheet and some rules: see
[v2 changes](#v2-changes-2026-12-23) below, which wins wherever the older sections disagree. Layout
demo for v2: [`flip7-layouts.html`](flip7-layouts.html) (layout A was chosen).

## v2 changes (2026-12-23)

From play-testing ("I was hunting a lot for players, they kept reordering"; totals should be more
prominent; a new round shouldn't need a tap each time) and the review findings:

- **Rows in seat order, always.** The round sheet no longer starts left of the dealer, so rows never
  move. The dealer has the star; the header reads "Bob deals · Cara flips first" and "to 200".
- **Strip layout (A).** Each player is a compact row: name with dealer star and their cards as chips
  (oldest give way to "…" on a long hand); their **game total in large type** with this round's points
  under it; and Bust and Stay. While they are in, the round score is an **editable number field**
  (showing the cards' score as its placeholder): type a called-out score and **Stay** (or Done) saves
  it; leave it empty and Stay uses the cards (Nathan: "There shouldn't be a type button"). There is no
  Type total sheet and no typed Flip 7 any more. A sideways strip of 44 pt card keys runs under the row
  (12 down to 0, most common first, then +2…+10 and ×2), with ⌫ fixed at its left. Stayed, bust and Flip 7 rows show the
  state tag instead of the buttons and no strip. The grid is adaptive (min 340 pt per column), so
  iPad, the Duo's inner screen and the Mac get two or more columns. The math line is gone (the round
  points show the result).
- **Rounds advance on their own.** "Play Round N" (or "Continue Round N") opens the sheet in play
  mode. When the change that ends a round lands, the round is scored and the next is dealt; a green
  banner "Round 4 scored. Cara deals." offers **Undo** for 6 seconds (undo restores that line and
  removes the new round if nothing was entered in it). When someone wins, an orange winner banner
  shows and no round is dealt. A tie at the target plays on. A round opened from the ledger only edits
  that round. Closing the sheet discards an automatically dealt round that is still untouched.
- **After a Flip 7 the round waits for the others.** A Flip 7 stops the flipping, but `isComplete`
  is now "no line flipping": the others are entered as **cards-only** (cards, ⌫, Type, **Bust**, and
  **Done** in place of Stay). Bust stays because the scorekeeper is often a step behind the table
  (review I1). A duplicate number still offers Bust or Second Chance.
- **Reopening a Flip 7 asks first** (it takes back the seventh number and the 15) (review I2).
- **Delete Round**, with a confirmation, from a ledger row's context menu or the sheet's ⋯ menu
  (review I3). The deal moves back a seat for the rounds after it.
- **Zero bonus (National Parks deck).** A New Game toggle, default on, stored as
  `Flip7Game.zeroBonus`: while a player holds the 0, every bonus card — each +N and the ×2 — is worth
  one more point, added after doubling. 0, 5, 8, ×2, +4 scores 13 × 2 + 4 + 2 = 32. Typed totals are
  taken as called. Nathan's description, 2026-12-23; the rule isn't in the published base rules.
- Persistence is unit-tested (a game with rounds saved to an on-disk store and fetched in a fresh
  context) (review I4); save failures are logged (`Logger`, category Flip7).

## Why

Nathan's table plays Flip 7. During a round, players stay at different times. Each one's cards sit in
front of them until the round ends. The scorekeeper wants two things:

- **Enter each player's cards as they stay**, rather than reconstructing everything at the end.
- **Never do the arithmetic** for ×2, modifiers and the Flip 7 bonus. Typing a called-out total must
  still work.

Success means one person can keep score for a whole game without anyone pausing to add up.

## Goals

- A **Flip 7** tile in the game grid, with the same new game → score sheet → round entry flow as
  the other modules.
- A **live round sheet**:
  - Every player is on one sheet, each with their own card pad.
  - The scorekeeper fills it in as players stay or bust.
  - The sheet saves on every tap. Leaving the app mid-round, locking the phone or quitting loses
    nothing.
- A player's round score comes from their cards, or from a typed total.
- Busts and Flip 7s are recorded and visible in the ledger.
- The game-end rules are encoded correctly, including the official tie rule.

## Non-goals (v1)

- **Flip 7 With a Vengeance**, which has different cards. Keep card values as data so it can be added
  later.
- **Tracking the deck.** For example, warning that a second 0 can't exist, or that two players can't
  both hold +4. The app trusts what is entered.
- **Action cards.** Freeze, Flip Three and Second Chance score nothing and get no keys. Second Chance
  shows up only as an answer to "duplicate number?".
- **Collaborative live entry from two devices.** CloudKit sync still works, but simultaneous edits
  to an open round are last-writer-wins.

## Anti-goals

- **Entry must never be slower than shouting a number.** A typed total is always one tap away.
- **A round that is still being played must never be counted.** A finished-looking score from it
  would be wrong.
- **The pads must not bury the ledger.** That is why the pads live in a sheet, not on the score
  sheet.

## Rules the module encodes

Sources: the publisher's FAQ (theop.games/pages/flip-7-faqs) and the Geeky Hobbies rules summary. The
official rulebook PDF could not be read as text, so check it if it disagrees.

**Deck.** For scoring, only these cards matter:
- Number cards 0–12. There are *n* copies of each number *n*, plus a single 0.
- Modifiers +2, +4, +6, +8 and +10, one of each.
- One ×2.

**A round.**
- Players flip cards one at a time and choose when to stay.
- A player who flips a number they already have **busts** and scores 0 for the round, modifiers
  included. Second Chance cancels one duplicate: both cards are discarded and the player carries on.
- The round ends when no one is still flipping, or **immediately** when a player has seven
  different numbers (**Flip 7**). *(v2: the module still waits for the others' cards to be entered.)*
- When a Flip 7 ends the round, players who were still flipping score what they hold.

**Round score.**

`(sum of numbers × 2 if ×2) + modifiers + 15 if Flip 7`

×2 doubles only the numbers, not the modifiers or the bonus. A bust scores 0.

Examples:
- 28 from numbers, ×2, +4 scores 60.
- Seven numbers summing to 42 score 57.

**Dealer.** The deal passes one seat left each round.

**Game end.**
- At the end of a round, if anyone has **200 or more**, the highest total wins.
- If two or more players are tied for the highest total at that point, **all players** continue
  with further rounds until there is a single winner. The FAQ: "all players continue playing
  additional rounds until there is one winner". So a third player can overtake the tied leaders and
  win. This differs from Uno, where tied players share the win.

## Approaches considered

The decision was where an unfinished round lives.

1. **The open round is just the latest round, entered in a sheet.** *(Chosen.)*
   - The game stores `rounds`. Whether a round is complete is derived from its lines.
   - The sheet writes to the model on every tap. Live entry and editing a finished round use one
     code path.
   - Trade-off: the sheet has no Cancel. Mistakes are undone with ⌫.
2. **A separate `currentRound` draft slot next to the finished rounds.**
   - Explicit, but two code paths, one for live entry and one for editing a finished round.
   - That split is where mismatched-scoring bugs creep in.
3. **The live round shown on the score sheet itself.**
   - Nothing to open, but on a phone the ledger is pushed off screen for the whole round.
   - It may come back later as an inline layout for wide screens.

Round-sheet layout: **B, a pad on every player's card** was chosen over A, rows with one shared
keypad. In B, players who stayed or busted collapse to one line, so the sheet shrinks as the round
goes on.

## Data model

The model follows the player system in `CLAUDE.md` ("Players"). Everything derived is computed.

```swift
enum Flip7LineState: String, Codable {
    case flipping      // still in the round
    case stayed        // banked; pad locked
    case bust          // scores 0
    case flipSeven     // seven different numbers; ends the round
}

enum Flip7Card: Codable, Hashable {
    case number(Int)                // 0...12
    case plus(Int)                  // 2, 4, 6, 8, 10
    case double                     // ×2
}

/// One player's part of one round.
struct Flip7Line: Codable, Equatable {
    var cards: [Flip7Card] = []     // in the order entered, so ⌫ removes the last one
    var bustNumber: Int?            // the duplicate that busted them, for display ("busted on 8")
    var typedTotal: Int?            // when set, the line's score is this and the cards are ignored
    var state = Flip7LineState.flipping

    // Derived from `cards`:
    var numbers: [Int]              // distinct, at most 7
    var modifiers: [Int]            // each at most once
    var hasDouble: Bool
    var numberSum: Int
    var score: Int                  // see below
}

struct Flip7Round: Codable, Identifiable, Equatable {
    var id = UUID()
    var date = Date.now
    var lines: [Flip7Line]          // one per player, seat order

    var isComplete: Bool            // any line .flipSeven, or no line .flipping
    var flipSevenIndex: Int?        // the (single) player with Flip 7
}

@Model final class Flip7Game {
    var id = UUID()
    var dateCreated = Date.now
    var lastModified = Date.now
    var players: [PlayerRef] = []
    var targetScore = 200
    var startingDealerIndex = 0
    var rounds: [Flip7Round] = []

    // Computed, never stored:
    var openRound: Flip7Round?      // the last round, if it is not complete (at most one ever)
    var completedRounds: [Flip7Round]
    func dealerIndex(forRound n: Int) -> Int   // (startingDealerIndex + n) % players.count
    var currentDealerIndex: Int     // dealer of the open round, else of the next round
    func cumulativeScore(for player: Int) -> Int   // completed rounds only
    var leaders: [Int]              // players on the highest total
    var isTiedAtTarget: Bool        // someone ≥ target, but leaders.count > 1: play on
    var isFinished: Bool            // someone ≥ target and exactly one leader, no open round
    var winnerIndex: Int?

    // Mutations (each bumps lastModified):
    func startRound()               // appends an empty round; no-op if one is open or game finished
    func update(round id: UUID, player: Int, _ change: (inout Flip7Line) -> Void)
    func deleteRound(id: UUID)
}
```

**`Flip7Line.score`:**
- `.bust` scores 0.
- With `typedTotal` set, the score is `typedTotal`. A typed total is the player's whole round score
  as called out, bonus included.
- Otherwise the score is `numberSum × (hasDouble ? 2 : 1) + modifiers.sum + (numbers.count == 7 ? 15 : 0)`.

**Type total** opens a small entry: a number field plus a choice of **Stayed** (the default) or
**Flip 7**. Saving sets `typedTotal` and that state, so a round where everyone typed completes
normally. A typed Flip 7 ends the round and shows the marker, but adds nothing, because the bonus is
assumed to be in the typed number. A bust needs no total: use the pad's **Bust** key. Tapping a
typed line's tag reopens it as `.flipping` with the typed total kept until it is cleared or
retyped. *(My call.)*

**Entry rules.** These live on `Flip7Line` and `Flip7Round` as plain, unit-tested functions; the views
only call them.

- **Adding a number** returns `.added`, `.duplicate` or `.full`.
  - `.duplicate`: the UI asks **"Bust, or Second Chance?"** Bust sets `.bust` and `bustNumber`.
    Second Chance changes nothing.
  - Reaching seven distinct numbers sets `.flipSeven` automatically.
- **Modifiers and ×2** toggle, since there is one of each in the deck. ⌫ removes the last card
  entered.
- **Stay** sets `.stayed`. Tapping the state tag of a stayed or bust line reopens it as `.flipping`.
- **Type total**: see above. Clearing the typed total returns the line to its cards.
- **Only one Flip 7 per round.** While one line is `.flipSeven`, the other lines can't reach
  `.flipSeven`. *(Changed in the build, after review:)* their pads stay open in a **cards-only**
  mode (`Flip7Round.entryMode(for:)` → `.cardsOnly`): numbers, modifiers, ⌫ and Type total, but no
  Stay or Bust, and a duplicate number does nothing, because the round is over and the cards they
  hold count. Reopening the Flip 7 line (its tag) gives back its seventh number.
- **Any round can be edited**, finished or not. If an edit reopens the last round (a line back to
  `.flipping`), it becomes the open round again, and its scores drop out of the totals until it
  completes.
- An edit that reopens an *earlier* round is allowed. The earlier round just doesn't count until
  it is completed again. A banner on the score sheet points at it. *(My call: the simplest rule that
  never counts a half-played round.)*

`Flip7Module.updatePlayerRefs` walks `Flip7Game.players`, the same way `UnoModule` does.
`modelTypes` is `[Flip7Game.self]`.

## Screens

### New Game

Copies `NewUnoGame` without the edition and scoring pickers:

- **Players:** 2–12, reorderable, with colour dots, validated with `PlayerSlot.problem`. The box says
  3+, but two-player games are common. *(My call.)*
- **"Play to":** a stepper, default 200, in steps of 25.
- **Starting dealer:** with Randomize, tracked by seat ID.

### Score sheet (`Flip7GameView`)

A ledger in the style of Phase 10 and Uno's points-against view.

- **Pinned header**, one column per player:
  - their colour bar and name
  - the dealer badge on the current dealer
  - their running total
  - a progress bar toward the target
- **Rows**, one per round, newest first. Each cell shows one of:
  - the player's score
  - **Bust** in red, instead of 0
  - a **Flip 7** marker beside the score
- **The open round** is the top row, labelled with its number and "playing", with partial scores greyed
  out. Tapping it reopens the sheet.
- **The toolbar button** reads **New Round** (`plus`) *(v2: **Play Round N**)*. It calls `startRound()` and opens the sheet.
  - While a round is open, it reads **Continue Round N** and opens that round instead.
  - It is disabled when the game is finished.
- **Banners:**
  - "Tied at 213. Play another round." (`isTiedAtTarget`)
  - "Round 3 isn't finished." for an earlier round left open by an edit
  - "Game over" with the winner, once finished
- Tapping any finished round opens the same sheet for that round.

### Round sheet (`Flip7RoundView`, option B — v1; v2 replaced it with the strip layout above)

Title "Round N", dealer subtitle, and a **Close** button. There is no Cancel, because every tap
saves.

One card per player, in seat order, starting left of the dealer *(my call: matches play order)*:

- **Header row:**
  - colour dot and name
  - the cards entered so far as chips: numbers, modifiers in amber, ×2 in pink
  - the line's score
  - the state tag: *flipping* / ✓ *stayed* / **BUST** / **FLIP 7**
- **The pad**, shown only while the player is `.flipping`:
  - number keys 0–12, dimmed when already held
  - +2, +4, +6, +8, +10 and ×2 as toggles
  - ⌫, **Bust**, **Type total**, and **Stay ✓**
- **The math line** under the chips, while a player has cards: `(3+7+9+12) 31 ×2 = 62 +4 = 66`.
- **Stayed, bust or typed lines** collapse to the header row. Tapping the tag reopens them.
- **When a Flip 7 ends the round:**
  - a banner reads "Dan flipped 7. Round over."
  - the remaining flipping lines collapse with their current scores
  - the sheet shows a **Done** button

On macOS and on wide size classes (iPad, the Duo inner screen) the player cards flow into a
two-column grid. Layout is by size class, never by idiom or orientation (vault note: ScorePad,
"iPhone Duo facts").

### List cell

Shows:
- the players with their colour markers and totals
- "Round N in progress" while a round is open
- `PlayerMarker` as a trophy for the winner once finished

Open games sit under "In Progress", finished ones under "Completed Games".

## Files

```
ScorePad/Modules/Flip7/
  Flip7Module.swift
  Flip7Game+GameSession.swift
  Model/   Flip7Game.swift  Flip7Round.swift (Flip7Round, Flip7Line, Flip7LineState, entry rules)
  Views/   NewFlip7Game.swift  Flip7DetailView.swift  Flip7GameView.swift
           Flip7RoundView.swift  Flip7PlayerPad.swift  Flip7ListCell.swift  Flip7Style.swift
  Tests/   Flip7Tests.swift
```

Register `Flip7Module()` in `ScorePadApp.modules`. The tile icon is up to the builder (an SF Symbol
such as `7.square.fill`).

## Left to the builder

- Exact colours, chip and key sizing, and animations.
- Whether the round sheet is a `.sheet` or a full-screen cover on iPhone. Pick whichever keeps the
  most pads visible.
- Preview mocks and the test file's organisation.

## Definition of done

**Model and rules** (unit tests in `Modules/Flip7/Tests/Flip7Tests.swift`, all passing):

- [ ] Score from cards:
  - [ ] plain sum
  - [ ] ×2 doubles numbers only
  - [ ] modifiers added after doubling
  - [ ] Flip 7 adds 15, not doubled
  - [ ] the FAQ examples: 28 ×2 +4 = 60, and a seven-number 42 = 57
- [ ] Bust scores 0 even with modifiers and ×2. A typed total overrides cards and sets `.stayed`
      (or `.flipSeven` when chosen). A typed Flip 7 adds nothing extra and ends the round. A round
      where every line is typed completes.
- [ ] Adding a duplicate returns `.duplicate`, and an eighth number returns `.full`. The seventh
      distinct number sets `.flipSeven`. ⌫ removes the last card and undoes an automatic Flip 7.
- [ ] Round completion:
  - [ ] complete when all lines are stayed or bust
  - [ ] complete immediately on a Flip 7, with flipping players' cards counting
  - [ ] never complete while someone is flipping without a Flip 7
  - [ ] only one Flip 7 per round
- [ ] Totals count completed rounds only. A reopened round drops out until it completes again.
- [ ] Dealer rotation per round, with the open round's dealer as the current dealer.
- [ ] Game end:
  - [ ] finished with a single leader ≥ target
  - [ ] a tie for the lead at or above the target is not finished (`isTiedAtTarget`) and allows
        another round for all players; a third player who overtakes the tied leaders then wins
  - [ ] not finished while a round is open
  - [ ] `startRound()` is a no-op when finished or when a round is already open
- [ ] `updatePlayerRefs` round-trips player refs, like the Uno test.

**Wiring:**

- [ ] `Flip7Module` is registered in `ScorePadApp.modules`. The tile appears in the game grid and
      sidebar.
- [ ] The schema includes `Flip7Game`. Rename, merge and delete checks cover Flip 7 games, with a
      test or a manual check that a player in a Flip 7 game can't be deleted.

**Screens:**

- [ ] The New Game sheet creates a game with players, target and dealer. Start is blocked by
      `PlayerSlot` problems.
- [ ] The round sheet (option B) works end to end:
  - [ ] chips and the math line
  - [ ] the dimmed held numbers
  - [ ] the Bust / Second Chance prompt
  - [ ] Stay
  - [ ] Type total
  - [ ] reopen by tapping a tag
  - [ ] the Flip 7 banner
- [ ] Persistence: closing and reopening the sheet mid-round, and killing and relaunching the app
      mid-round, keep every entered card.
- [ ] The score sheet:
  - [ ] the ledger with Bust and Flip 7 markers
  - [ ] the in-progress row
  - [ ] New Round / Continue Round N
  - [ ] the tie banner
  - [ ] game over with the winner
- [ ] The list cell shows totals, "Round N in progress" and the winner trophy. The game moves to
      Completed Games when finished.
- [ ] SwiftUI previews for the game view, round sheet and list cell, built from a mock game.

**Quality gates:**

- [ ] Builds for iOS and macOS with no new warnings.
- [ ] The full test suite passes, with the count reported. It was 363 before this work.
- [ ] Played through a mock game in the simulator on an iPhone. Layout checked on the iPhone Duo
      outer and inner displays (or iPad) and on macOS. Six players fit without the pads becoming
      unusable.
- [ ] Code review pass (`/code-review`). Findings fixed or explicitly deferred.

**Records:**

- [ ] `CLAUDE.md`: Flip 7 added to "What This Is", the project tree and a "Flip 7 Module" section.
- [ ] This document's status updated to "v1 implemented", with any decisions changed during the
      build.
- [ ] Release checklist memory: `CD_Flip7Game` added to the CloudKit schema deploy list.
- [ ] Vault: a `wiki/projects/ScorePad.md` log entry.
- [ ] PR opened from `modules/flip7`, merged with `--no-ff`, worktree and branch removed.

## Open questions

None open. The builder check (2026-12-23) raised three. All were settled without changing what
gets built:
- **The tie rule:** answered by the FAQ (all players play on).
- **Typed lines:** state set by the Type total entry (my call).
- **Card storage:** one ordered `cards` list, so ⌫ knows what came last (my call).
