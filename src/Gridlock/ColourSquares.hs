-- | Terminal glyphs for filled cells.
module Gridlock.ColourSquares (square) where

import Gridlock.Types (Colour (..))
import System.Console.ANSI qualified as ANSI

-- | Draw a colour's initial on a matching background, then reset the terminal.
square :: Colour -> String
square colour =
  let (background, initial) = case colour of
        Red -> (ANSI.Red, 'R')
        Green -> (ANSI.Green, 'G')
        Yellow -> (ANSI.Yellow, 'Y')
        Blue -> (ANSI.Blue, 'B')
        Magenta -> (ANSI.Magenta, 'M')
        Cyan -> (ANSI.Cyan, 'C')
      paint = ANSI.SetColor ANSI.Background ANSI.Dull background
   in ANSI.setSGRCode [paint] ++ [initial] ++ ANSI.setSGRCode [ANSI.Reset]
