-- | Regression tests for transcript validation and terminal replay.
module Main (main) where

import Data.List (isInfixOf, isPrefixOf)
import Data.Map qualified as Map
import Data.Set qualified as Set
import Gridlock.DrawGrid (drawGrid)
import Gridlock.Parser (checkGameState, parseGame)
import Gridlock.Types
import System.Exit (ExitCode (ExitSuccess))
import System.Process (readProcessWithExitCode)
import Test.Tasty (TestTree, defaultMain, testGroup)
import Test.Tasty.HUnit (assertBool, assertFailure, testCase, (@?=))
import Text.Megaparsec (errorBundlePretty, runParser)

main :: IO ()
main =
  defaultMain $
    testGroup "Gridlock" [parserTests, replayTests]

examplePath :: FilePath
examplePath = "examples/duel.gridlock"

-- | Build small input variations without changing unrelated lines.
transcript :: [String] -> String
transcript body =
  unlines (["GRIDLOCK", "Players: Iris, Sol.", "Grid: 3x1.", "Colours: cyan."] ++ body)

firstMove, secondMove :: String
firstMove = "Iris plays cyan at (0,0)."
secondMove = "Sol plays cyan at (2,0)."

-- | Check the reason for rejection so an unrelated failure cannot pass the test.
rejects :: String -> String -> String -> TestTree
rejects label input expected =
  testCase label $
    case runParser parseGame "test" input of
      Left err -> do
        let diagnostic = errorBundlePretty err
        assertBool diagnostic (expected `isInfixOf` diagnostic)
      Right record -> assertFailure ("Unexpectedly accepted " ++ show record)

parserTests :: TestTree
parserTests =
  testGroup
    "Transcript"
    [ testCase "the next player loses on an initially empty 0x0 board" $
        let input = unlines ["GRIDLOCK", "Players: Lou, Kit.", "Grid: 0x0.", "Colours: red, blue.", "Lou cannot move.", "Kit wins!"]
         in case runParser parseGame "test" input of
              Left err -> assertFailure (errorBundlePretty err)
              Right record -> record @?= GameRecord ["Lou", "Kit"] [Grid 0 0 Map.empty] (Set.fromList [Red, Blue]),
      testCase "a recorded move may repeat a neighbour's colour while play is open" $
        let input = transcript [firstMove, "Sol plays cyan at (1,0).", "Iris cannot move.", "Sol wins!"]
         in case runParser parseGame "test" input of
              Left err -> assertFailure (errorBundlePretty err)
              Right record -> length (grids record) @?= 3,
      rejects "requires the file header" "" "GRIDLOCK",
      rejects "requires a result after the last move" (transcript [firstMove, secondMove]) "end of input",
      rejects "requires alternating turns" (transcript ["Sol plays cyan at (0,0)."]) "Unexpected player (Sol)",
      rejects "checks the palette" (transcript ["Iris plays blue at (0,0)."]) "Blue not in set of colours",
      rejects "checks the column" (transcript ["Iris plays cyan at (3,0)."]) "x coordinate (3) is out of bounds",
      rejects "checks the row" (transcript ["Iris plays cyan at (0,1)."]) "y coordinate (1) is out of bounds",
      rejects "requires an empty destination" (transcript [firstMove, "Sol plays cyan at (0,0)."]) "Invalid coordinates",
      rejects "rejects an early ending" (transcript [firstMove, "Sol cannot move.", "Iris wins!"]) "Valid move exists",
      rejects "rejects a move after play is blocked" (transcript [firstMove, secondMove, "Iris plays cyan at (1,0)."]) "No valid moves available",
      rejects "checks the player who cannot move" (transcript [firstMove, secondMove, "Sol cannot move.", "Iris wins!"]) "Expected Iris to lose",
      rejects "checks the declared winner" (transcript [firstMove, secondMove, "Iris cannot move.", "Iris wins!"]) "Expected Sol to win"
    ]

replayTests :: TestTree
replayTests =
  testGroup
    "Replay"
    [ testCase "the sample preserves each board and ends with a blocked empty cell" $ do
        input <- readFile examplePath
        case runParser parseGame examplePath input of
          Left err -> assertFailure (errorBundlePretty err)
          Right record -> do
            let row cells = Grid 3 1 (Map.fromList (zip [(0, 0), (1, 0), (2, 0)] cells))
                token = Filled Cyan
            players record @?= ["Iris", "Sol"]
            colours record @?= Set.singleton Cyan
            grids record @?= [row [Empty, Empty, Empty], row [token, Empty, Empty], row [token, Empty, token]]
            map (\grid -> checkGameState grid (colours record)) (grids record) @?= [True, True, False],
      testCase "only orthogonal neighbours can block a palette colour" $ do
        let cells = Map.fromList [((0, 0), Empty), ((1, 0), Filled Red), ((0, 1), Filled Red), ((1, 1), Filled Cyan)]
            palette = Set.fromList [Red, Cyan]
        checkGameState (Grid 2 2 cells) palette @?= True
        checkGameState (Grid 2 2 (Map.insert (0, 1) (Filled Cyan) cells)) palette @?= False,
      testCase "a token has a letter, a colour and a reset before the next cell" $
        drawGrid (Grid 2 1 (Map.fromList [((0, 0), Filled Magenta), ((1, 0), Empty)]))
          @?= "+--+\n|\ESC[45mM\ESC[0m |\n+--+",
      testCase "the viewer steps both ways and stops at either end" $ do
        let commands = unlines ["2", "1", "1", "1", "2", "3"]
        (status, output, errors) <- readProcessWithExitCode "gridlock" [examplePath] commands
        (status, errors) @?= (ExitSuccess, "")
        filter ("Move " `isPrefixOf`) (lines output)
          @?= ["Move 0/2", "Move 0/2", "Move 1/2", "Move 2/2", "Move 2/2", "Move 1/2"]
        assertBool output ("Exiting..." `elem` lines output)
    ]
