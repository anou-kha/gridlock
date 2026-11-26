-- | Board representation and the snapshots produced while reading a game.
module Gridlock.Types where

import Data.Map (Map)
import Data.Set (Set)

-- | Name as written in the transcript.
type Player = String

-- | Zero-based column and row, with the origin at the top left.
type Coord = (Int, Int)

-- | A token and its corresponding terminal colour.
data Colour = Red | Green | Yellow | Blue | Magenta | Cyan
  deriving (Eq, Ord, Bounded, Enum, Read, Show)

-- | Contents of one board position.
data Cell = Empty | Filled Colour
  deriving (Eq, Ord, Read, Show)

-- | A board snapshot contains a cell for every coordinate inside its bounds.
data Grid = Grid
  { width :: Int,
    height :: Int,
    rep :: Map Coord Cell
  }
  deriving (Eq, Ord, Read, Show)

-- | The player order, board history (starting at move zero), and palette.
data GameRecord = GameRecord
  { players :: [Player],
    grids :: [Grid],
    colours :: Set Colour
  }
  deriving (Eq, Ord, Read, Show)

-- | The parser carries this state from one move to the next.
data GameState = GameState
  { currentGrid :: Grid,
    playerList :: [Player],
    -- | True when the first player is due to move.
    p1Turn :: Bool,
    prevGrids :: [Grid],
    colourSet :: Set Colour
  }
