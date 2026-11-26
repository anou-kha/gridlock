-- | Command-line entry point and interactive navigation through a replay.
module Main where

import Control.Monad (when)
import Control.Monad.State (StateT, evalStateT, get, lift, put)
import Gridlock.DrawGrid (drawGrid)
import Gridlock.Parser (parseGame)
import Gridlock.Types (GameRecord (..))
import System.Environment (getArgs)
import Text.Megaparsec (errorBundlePretty, runParser)

-- | The index of the displayed snapshot, paired with terminal I/O.
type NavState = StateT Int IO

-- | Open the transcript named on the command line.
main :: IO ()
main = do
  args <- getArgs
  case args of
    [filename] -> processFile filename
    _ -> putStrLn "Use: stack run -- filename.gridlock"

-- | Print a parse diagnostic or start the replay on the empty board.
processFile :: FilePath -> IO ()
processFile filename = do
  contents <- readFile filename
  case runParser parseGame "" contents of
    Left err -> putStrLn $ "Error parsing file: " ++ errorBundlePretty err
    Right record -> do
      putStrLn $ "Successfully parsed: " ++ filename
      putStrLn $ "Players: " ++ show (players record)
      putStrLn $ "Colours: " ++ show (colours record)
      evalStateT (navigationControl record) 0

-- | Display the current board and handle input until the viewer exits.
navigationControl :: GameRecord -> NavState ()
navigationControl record = do
  currentIndex <- get
  let history = grids record
      maxIndex = length history - 1
  lift $ putStrLn ("Move " ++ show currentIndex ++ "/" ++ show maxIndex)
  lift $ putStrLn $ drawGrid (history !! currentIndex)
  lift $ putStrLn "Navigation controls:\n1. Next move\n2. Previous move\n3. Exit"
  command <- lift getLine
  case command of
    "1" -> do
      when (currentIndex < maxIndex) $ put (currentIndex + 1)
      navigationControl record
    "2" -> do
      when (currentIndex > 0) $ put (currentIndex - 1)
      navigationControl record
    "3" -> lift $ putStrLn "Exiting..."
    _ -> do
      lift $ putStrLn "Invalid input."
      navigationControl record
