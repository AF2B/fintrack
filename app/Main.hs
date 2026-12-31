{-# LANGUAGE TemplateHaskell #-}

-- | The whole platform in one program: the first word chooses a service.
module Main (main) where

import Data.ByteString (ByteString)
import Data.FileEmbed (embedFile)
import Data.Text qualified as Text
import Data.Version (showVersion)
import FinTrack.Coupons qualified as Coupons
import FinTrack.Gateway qualified as Gateway
import FinTrack.Goals qualified as Goals
import FinTrack.Ledger qualified as Ledger
import FinTrack.Reporting qualified as Reporting
import FinTrack.Service.Program (run)
import FinTrack.Site (readArchive, withSite)
import Paths_fintrack (version)
import System.Exit (die)

main :: IO ()
main = do
  files <-
    either (die . Text.unpack . ("the site inside the program: " <>)) pure (readArchive siteArchive)
  run release . map ($ release) $
    [ Gateway.programInside (withSite files)
    , Ledger.program
    , Goals.program
    , Reporting.program
    , Coupons.program
    ]
 where
  release = Text.pack ("v" <> showVersion version)

-- | The program needs no other file to show the site.
siteArchive :: ByteString
siteArchive = $(embedFile "site/fintrack-site.tar.gz")
