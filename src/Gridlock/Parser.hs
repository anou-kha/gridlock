-- | Parse a game transcript, checking turns and building a board history.
module Gridlock.Parser where

import Control.Monad (unless, when)
import Data.Functor (void)
import Data.Map qualified as Map
import Data.Set (Set)
import Data.Set qualified as Set
import Data.Void (Void)
import Gridlock.Types
import Text.Megaparsec
import Text.Megaparsec.Char
import Text.Megaparsec.Char.Lexer (decimal)

-- | A character parser with Megaparsec's standard error messages.
type Parser = Parsec Void String

-- | Read the header, play through the moves, and verify the declared result.
parseGame :: Parser GameRecord
parseGame = do
  gameTitle
  names <- parsePlayers
  (w, h) <- parseGridInfo
  let initialCells = [((x, y), Empty) | x <- [0 .. w - 1], y <- [0 .. h - 1]]
      initialGrid = Grid w h (Map.fromList initialCells)
  palette <- parseColours
  let initialState =
        GameState
          { currentGrid = initialGrid,
            playerList = names,
            p1Turn = True,
            prevGrids = [initialGrid],
            colourSet = palette
          }
  extractGameRecord <$> parseMoves initialState

-- | Consume the opening line of a transcript.
gameTitle :: Parser ()
gameTitle = string "GRIDLOCK" >> lineEnding

-- | Read the two names in turn order.
parsePlayers :: Parser [Player]
parsePlayers = do
  void $ string "Players: "
  first <- some letterChar
  void $ string ", "
  second <- some letterChar
  char '.' >> lineEnding
  pure [first, second]

-- | Read the number of columns and rows.
parseGridInfo :: Parser Coord
parseGridInfo = do
  void $ string "Grid: "
  w <- decimal
  void $ char 'x'
  h <- decimal
  char '.' >> lineEnding
  when (w < 0 || h < 0) $ fail "Negative dimensions not allowed"
  pure (w, h)

-- | Parse a move's coordinates and check each axis against the grid.
parseCoordinates :: Int -> Int -> Parser Coord
parseCoordinates w h = do
  void $ char '('
  x <- decimal
  void $ char ','
  y <- decimal
  void $ char ')'
  unless (x >= 0 && x < w) $
    fail ("The x coordinate (" ++ show x ++ ") is out of bounds. Must be within: 0-" ++ show w)
  unless (y >= 0 && y < h) $
    fail ("The y coordinate (" ++ show y ++ ") is out of bounds. Must be within: 0-" ++ show h)
  pure (x, y)

-- | Read the nonempty palette shared by both players.
parseColours :: Parser (Set Colour)
parseColours = do
  void $ string "Colours: "
  palette <- Set.fromList <$> sepBy1 parseColour (string ", ")
  char '.' >> lineEnding
  pure palette

-- | Match a lowercase colour name.
parseColour :: Parser Colour
parseColour =
  choice
    [ Red <$ string "red",
      Green <$ string "green",
      Yellow <$ string "yellow",
      Blue <$ string "blue",
      Magenta <$ string "magenta",
      Cyan <$ string "cyan"
    ]

-- | Check the player, palette and destination, then append the resulting board.
parseMove :: GameState -> Parser GameState
parseMove gameState = do
  let grid = currentGrid gameState
      palette = colourSet gameState
      names = playerList gameState
      expectedPlayer = if p1Turn gameState then head names else last names
  unless (checkGameState grid palette) $
    fail "No valid moves available, game should have already ended."
  player <- some letterChar
  when (player /= expectedPlayer) $
    fail ("Unexpected player (" ++ player ++ "). Should be " ++ expectedPlayer ++ "'s turn.")
  void $ string " plays "
  colour <- parseColour
  when (colour `Set.notMember` palette) $
    fail (show colour ++ " not in set of colours: " ++ show (Set.toList palette))
  void $ string " at "
  coord <- parseCoordinates (width grid) (height grid)
  when (Map.lookup coord (rep grid) /= Just Empty) $
    fail ("Invalid coordinates: " ++ show coord)
  char '.' >> lineEnding
  let newGrid = applyMove grid colour coord
  pure
    gameState
      { currentGrid = newGrid,
        p1Turn = not (p1Turn gameState),
        prevGrids = prevGrids gameState ++ [newGrid]
      }

-- | Fill a cell. The caller must supply an empty, in-bounds coordinate.
applyMove :: Grid -> Colour -> Coord -> Grid
applyMove grid colour coord =
  case Map.lookup coord (rep grid) of
    Just Empty -> grid {rep = Map.insert coord (Filled colour) (rep grid)}
    Just (Filled _) -> error ("Coordinates: " ++ show coord ++ " already contain a colour")
    Nothing -> error ("Coordinates: " ++ show coord ++ " not in grid.")

-- | Consume successive moves until the result lines begin.
parseMoves :: GameState -> Parser GameState
parseMoves gameState = do
  move <- lookAhead $ optional $ try (some letterChar >> string " plays ")
  case move of
    Just _ -> parseMove gameState >>= parseMoves
    Nothing -> parseFinalCondition gameState >> pure gameState

-- | Verify that play is blocked and both names in the result match the turn.
parseFinalCondition :: GameState -> Parser ()
parseFinalCondition gameState = do
  let names = playerList gameState
      expectedLoser = if p1Turn gameState then head names else last names
      expectedWinner = if p1Turn gameState then last names else head names
  when (checkGameState (currentGrid gameState) (colourSet gameState)) $
    fail "Valid move exists, game has incorrectly finished."
  losingPlayer <- some letterChar
  string " cannot move." >> lineEnding
  when (losingPlayer /= expectedLoser) $
    fail ("Expected " ++ expectedLoser ++ " to lose but got: " ++ losingPlayer)
  winningPlayer <- some letterChar
  void $ string " wins!"
  when (winningPlayer /= expectedWinner) $
    fail ("Expected " ++ expectedWinner ++ " to win but got: " ++ winningPlayer)

-- | Can any empty cell still take a colour absent from its neighbours?
checkGameState :: Grid -> Set Colour -> Bool
checkGameState grid palette =
  let coords = [(x, y) | x <- [0 .. width grid - 1], y <- [0 .. height grid - 1]]
   in any (\coord -> checkAdjacentSquares grid coord palette) coords

-- | Check the four orthogonal neighbours of a candidate cell.
checkAdjacentSquares :: Grid -> Coord -> Set Colour -> Bool
checkAdjacentSquares grid (x, y) palette =
  let neighbours = [(x, y - 1), (x, y + 1), (x - 1, y), (x + 1, y)]
      onBoard = filter (isValidCoord grid) neighbours
      filled = filter (not . isEmptySquare grid) onBoard
      adjacentColours = Set.fromList (map (getColour grid) filled)
   in isEmptySquare grid (x, y) && adjacentColours /= palette

-- | Look up whether the coordinate contains an empty cell.
isEmptySquare :: Grid -> Coord -> Bool
isEmptySquare grid coord = Map.lookup coord (rep grid) == Just Empty

-- | Read the colour at a coordinate already known to hold a filled cell.
getColour :: Grid -> Coord -> Colour
getColour grid coord =
  case Map.lookup coord (rep grid) of
    Nothing -> error ("Coordinate " ++ show coord ++ " does not exist")
    Just Empty -> error ("Coordinate " ++ show coord ++ " contains an empty square")
    Just (Filled colour) -> colour

-- | Keep the metadata and ordered snapshots needed for replay.
extractGameRecord :: GameState -> GameRecord
extractGameRecord gameState =
  GameRecord
    { players = playerList gameState,
      grids = prevGrids gameState,
      colours = colourSet gameState
    }

-- | Test membership in the grid's zero-based coordinate range.
isValidCoord :: Grid -> Coord -> Bool
isValidCoord grid (x, y) =
  x >= 0 && x <= width grid - 1 && y >= 0 && y <= height grid - 1

-- | Consume a line feed and any blank lines that follow.
lineEnding :: Parser ()
lineEnding = void $ some newline
