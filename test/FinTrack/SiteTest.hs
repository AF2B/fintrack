module FinTrack.SiteTest (tests) where

import Codec.Archive.Tar qualified as Tar
import Codec.Archive.Tar.Entry qualified as Tar
import Codec.Compression.GZip (compress)
import Control.Monad (void)
import Data.ByteString (ByteString)
import Data.ByteString.Lazy qualified as Lazy
import Data.Foldable (for_)
import FinTrack.Site (readArchive, withSite)
import Network.HTTP.Types (ok200, statusCode)
import Network.Wai (Application, defaultRequest, rawPathInfo, requestHeaders, responseLBS)
import Network.Wai.Test (SResponse (..), request, runSession, setPath)
import Test.Tasty (TestTree, testGroup)
import Test.Tasty.HUnit (testCase, (@?=))

tests :: TestTree
tests =
  testGroup
    "site"
    [ testCase "shows a page at every address that is not a file" $
        for_ ["/", "/historico", "/metas/qualquer"] $ \path -> do
          answer <- ask path
          (statusCode (simpleStatus answer), simpleBody answer) @?= (200, page)
          header "Content-Type" answer @?= Just "text/html"
          header "Cache-Control" answer @?= Just "no-cache"
    , testCase "keeps a built file forever, and a font for a day" $ do
        script <- ask "/assets/index-1.js"
        header "Cache-Control" script @?= Just "public, max-age=31536000, immutable"
        font <- ask "/fonts/Inter.ttf"
        header "Cache-Control" font @?= Just "public, max-age=86400"
    , testCase "never answers a page instead of a file that is gone" $ do
        answer <- ask "/assets/index-0.js"
        statusCode (simpleStatus answer) @?= 404
        header "Cache-Control" answer @?= Just "no-cache"
    , testCase "takes the prefix out of what goes to the gateway"
        $ for_
          [ ("/api/months", "/months")
          , ("/api/goals/a%2Fb?x=1", "/goals/a%2Fb")
          , ("/api", "/")
          , ("/healthz", "/healthz")
          ]
        $ \(path, expected) -> do
          answer <- ask path
          simpleBody answer @?= Lazy.fromStrict ("gateway " <> expected)
          header "Cache-Control" answer @?= Just "no-store"
    , testCase "protects every answer" $
        for_ ["/", "/assets/index-1.js", "/assets/gone.js", "/api/months"] $ \path -> do
          answer <- ask path
          header "X-Content-Type-Options" answer @?= Just "nosniff"
          header "Referrer-Policy" answer @?= Just "no-referrer"
          void (header "Content-Security-Policy" answer) @?= Just ()
    , testCase "does not send again what the browser has" $ do
        first <- ask "/"
        let tag = maybe [] (\value -> [("If-None-Match", value)]) (header "ETag" first)
        second <- askWith tag "/"
        statusCode (simpleStatus second) @?= 304
    , testCase "compresses for who accepts it" $ do
        answer <- askWith [("Accept-Encoding", "gzip")] "/assets/index-1.js"
        header "Content-Encoding" answer @?= Just "gzip"
    , testCase "reads the files of an archive, without its folders" $ do
        entries <- traverse entryOf files
        let folder = Tar.directoryEntry <$> Tar.toTarPath True "assets"
            archive = compress (Tar.write (either (const []) pure folder <> entries))
        readArchive (Lazy.toStrict archive) @?= Right files
    , testCase "says that something is not an archive" $
        either (const True) (const False) (readArchive (Lazy.toStrict (compress "not an archive"))) @?= True
    ]
 where
  ask = askWith []
  askWith headers path =
    runSession
      (request (setPath defaultRequest{requestHeaders = headers} path))
      (withSite files gateway)
  header name = lookup name . simpleHeaders

entryOf :: (FilePath, ByteString) -> IO Tar.Entry
entryOf (path, content) =
  either
    fail
    (\name -> pure (Tar.fileEntry name (Lazy.fromStrict content)))
    (Tar.toTarPath False path)

page :: Lazy.ByteString
page = "<!doctype html><title>FinTrack</title>"

files :: [(FilePath, ByteString)]
files =
  [ ("index.html", Lazy.toStrict page)
  , ("assets/index-1.js", mconcat (replicate 200 "console.log('hello');"))
  , ("fonts/Inter.ttf", "font")
  ]

-- | Tells the address that it receives.
gateway :: Application
gateway received respond =
  respond
    ( responseLBS
        ok200
        [("Cache-Control", "no-store"), ("Content-Type", "text/plain")]
        (Lazy.fromStrict ("gateway " <> rawPathInfo received))
    )
