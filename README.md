# Gridlock

Gridlock is a Haskell command-line tool for replaying recorded games of Gridlock, a two-player colouring game. Open a `.gridlock` file to step forwards and backwards from the empty board to the final position. If the parser detects an error, the viewer shows where it occurred in the transcript.

## Game rules

Two players take turns on an initially empty rectangular grid. On each turn, the player fills one empty cell with a colour from the shared palette. Cells that share an edge must have different colours. Cells that touch only at a corner may match.

A player loses when they have no legal move, and the other player wins. A board can still have empty cells at that point.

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

The header gives the players in turn order, the board size as width by height, and the available colours. A move uses `(x,y)` for the column and row, counting from `(0,0)` at the top left. Either dimension may be zero. The palette contains at least one of red, green, yellow, blue, magenta or cyan. [Example file](examples/duel.gridlock)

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

Enter `1` twice to see Sol's winning position. The blank between the two `C` cells is the only space left. Iris cannot fill it with cyan because it shares an edge with cyan, and the palette has no other colour.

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

**Parsing.** The Megaparsec parser passes a `GameState` from one recorded turn to the next. It checks whose turn it is, whether the colour is in the palette, and whether the destination is in bounds and empty. To verify the result, it looks for any cell where a legal move remains and checks the names of the losing and winning players.

**Replay.** A `GameRecord` holds the empty board and one immutable `Map (Int, Int) Cell` snapshot per move. The viewer uses `StateT Int IO` to keep the current snapshot index while reading commands and drawing the board. Moving backwards retrieves the previous snapshot directly. Filled cells display their colour's initial on a matching terminal background.

## Known parser limitations

- The endgame check considers neighbouring colours. The move parser can still accept an illegal placement. For example, changing Sol's move above to `(1,0)` puts cyan beside Iris's cyan. The current parser accepts that transcript.
- A transcript should finish with the winner line. The parser stops at `wins!` and ignores any text that follows.

## Project structure

| Path | Contents |
| --- | --- |
| `app/Main.hs` | Command-line entry point and replay controls |
| `src/Gridlock/Parser.hs` | Transcript grammar, move checks and endgame detection |
| `src/Gridlock/Types.hs` | Board, parser state and replay record |
| `src/Gridlock/DrawGrid.hs`, `src/Gridlock/ColourSquares.hs` | Board layout and ANSI colour rendering |
| `examples/duel.gridlock` | Two-move replay shown above |
| `test/Spec.hs` | Tasty tests for parsing, replay and rendering |
