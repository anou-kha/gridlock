# Gridlock

Gridlock is a Haskell terminal viewer for two-player strategy game transcripts. It reads a `.gridlock` file, checks the moves and declared winner, and lets you step through the board one turn at a time. Each token has a letter as well as a background colour, so the board is readable in plain text.

## Build and run

From the project root, Stack uses the pinned LTS 21.25 snapshot and GHC 9.4.8. The first build downloads the compiler and dependencies as needed. [Stack installation](https://docs.haskellstack.org/en/stable/install_and_upgrade/)

```sh
stack build
stack test
stack run -- examples/duel.gridlock
```

For Cabal, select GHC 9.4.8 and run the following from the same directory. The package pins direct dependencies and `cabal.project` fixes the package-index date.

```sh
cabal update
cabal build all
cabal test all
cabal run gridlock -- examples/duel.gridlock
```

## Example game

Iris and Sol take opposite ends of a three-cell board. Cyan is the only available colour. After Sol's turn, both neighbours of the empty middle cell are cyan, so Iris has no move. [Example file](examples/duel.gridlock)

```text
GRIDLOCK
Players: Iris, Sol.
Grid: 3x1.
Colours: cyan.

Iris plays cyan at (0,0).
Sol plays cyan at (2,0).
Iris cannot move.
Sol wins!
```

The replay opens at move zero. Enter `1` twice to see the final board. In a terminal, the two `C` cells have cyan backgrounds.

```text
Move 2/2
+---+
|C C|
+---+
Navigation controls:
1. Next move
2. Previous move
3. Exit
```

## Design

**Parsing.** Megaparsec reads the header, then passes a `GameState` from one move parser to the next. Each move checks the turn, palette, coordinate bounds and cell occupancy. A recorded move can place a colour beside the same colour while play is open. To decide when play ends, the parser looks for any empty cell with a palette colour absent from its four orthogonal neighbours. Once the board is blocked, it checks both names in the result and finishes at the winner's exclamation mark.

**Replay.** A `GameRecord` holds the empty board and one immutable snapshot per move. Each board is a `Map (Int, Int) Cell`, indexed by column and row from the top left. The viewer uses `StateT Int IO` to track the displayed snapshot while reading commands and drawing the board. Stepping backwards retrieves an earlier snapshot directly. At either end of the history, stepping farther displays the same board again.

## Project structure

| Path | Contents |
| --- | --- |
| `app/Main.hs` | Command-line entry point and replay controls |
| `src/Gridlock/Parser.hs` | Transcript grammar, move checks and endgame detection |
| `src/Gridlock/Types.hs` | Board, parser state and replay record |
| `src/Gridlock/DrawGrid.hs`, `ColourSquares.hs` | Board layout and ANSI colour rendering |
| `examples/duel.gridlock` | Playable sample transcript |
| `test/Spec.hs` | Tasty tests for parsing, replay and rendering |
