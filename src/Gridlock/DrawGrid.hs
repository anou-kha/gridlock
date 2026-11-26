-- | Render a board snapshot for the terminal.
module Gridlock.DrawGrid (drawGrid, extractCellString) where

import Data.Map qualified as Map
import Gridlock.ColourSquares (square)
import Gridlock.Types

-- | Draw the rows from top to bottom inside an ASCII border.
drawGrid :: Grid -> String
drawGrid grid =
  let border = "+" ++ replicate (width grid) '-' ++ "+"
      cellAt x y = case Map.lookup (x, y) (rep grid) of
        Nothing -> error "Key not found in map."
        Just cell -> extractCellString cell
      rowString y = "|" ++ concat [cellAt x y | x <- [0 .. width grid - 1]] ++ "|\n"
   in border ++ "\n" ++ concat [rowString y | y <- [0 .. height grid - 1]] ++ border

-- | Use one terminal column for each cell, including empty ones.
extractCellString :: Cell -> String
extractCellString Empty = " "
extractCellString (Filled colour) = square colour
