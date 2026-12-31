module Main (main) where

import FinTrack.SiteTest qualified as SiteTest
import Test.Tasty (defaultMain)

main :: IO ()
main = defaultMain SiteTest.tests
