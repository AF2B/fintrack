-- | Shows the site, and sends what is below @/api@ to the gateway: for a browser, all of
-- it is one address.
module FinTrack.Site
  ( withSite
  , readArchive
  )
where

import Codec.Archive.Tar qualified as Tar
import Codec.Compression.GZip (decompress)
import Data.Bifunctor (first)
import Data.ByteString (ByteString)
import Data.ByteString qualified as Bytes
import Data.ByteString.Lazy qualified as Lazy
import Data.Set (Set)
import Data.Set qualified as Set
import Data.Text (Text)
import Data.Text qualified as Text
import Network.HTTP.Types (Header, ResponseHeaders, notFound404)
import Network.Wai
import Network.Wai.Application.Static (embeddedSettings, staticApp)
import Network.Wai.Middleware.Gzip (GzipFiles (..), GzipSettings (..), defaultGzipSettings, gzip)
import System.FilePath (normalise)
import WaiAppStatic.Types (StaticSettings (ssUseHash))

-- | Reads the files of the site from a @.tar.gz@, each one with its path, such as
-- @assets\/index.js@.
readArchive
  :: ByteString
  -> Either Text [(FilePath, ByteString)]
  -- ^ what is wrong with an archive that cannot be read
readArchive =
  first Text.show
    . Tar.foldEntries (\entry -> fmap (file entry <>)) (Right []) Left
    . Tar.read
    . decompress
    . Lazy.fromStrict
 where
  file entry = case Tar.entryContent entry of
    Tar.NormalFile content _ -> [(normalise (Tar.entryPath entry), Lazy.toStrict content)]
    _ -> [] -- the folders

-- | Puts the site in front of the gateway.
withSite
  :: [(FilePath, ByteString)]
  -- ^ the files of the site, such as @index.html@, and what each one has
  -> Middleware
withSite files gateway = gzip compression (protected answer)
 where
  compression = defaultGzipSettings{gzipFiles = GzipCompress}
  names = Set.fromList (map (Text.pack . fst) files)
  static = staticApp (embeddedSettings files){ssUseHash = True} -- a browser asks whether it changed
  answer request = case destinationOf names (pathInfo request) of
    Gateway path -> gateway (below path request)
    File path -> keeping (lifetimeOf path) static request{pathInfo = path}
    Missing -> keeping Asked nothingThere request

-- | What answers an address.
data Destination
  = Gateway [Text]
  | File [Text]
  | Missing

destinationOf :: Set Text -> [Text] -> Destination
destinationOf names = \case
  "api" : rest -> Gateway rest
  path
    | path `elem` [["healthz"], ["readyz"]] -> Gateway path
    | Text.intercalate "/" path `Set.member` names -> File path
    -- A browser with an older page asks for a file that is gone: a page is no answer.
    | take 1 path == ["assets"] -> Missing
    | otherwise -> File ["index.html"] -- the site itself knows its pages

-- | The gateway sees its own addresses, without the prefix that the site uses.
below :: [Text] -> Request -> Request
below path request = request{pathInfo = path, rawPathInfo = raw}
 where
  original = rawPathInfo request
  raw = maybe original withSlash (Bytes.stripPrefix "/api" original)
  withSlash rest = if Bytes.null rest then "/" else rest

nothingThere :: Application
nothingThere _ respond = respond (responseLBS notFound404 [] "")

-- | For how long a browser may use a file without asking again.
data Lifetime
  = -- | the name of the file changes with what it has
    Forever
  | Day
  | Asked

lifetimeOf :: [Text] -> Lifetime
lifetimeOf path = case take 1 path of
  ["assets"] -> Forever
  ["fonts"] -> Day
  _ -> Asked

keeping :: Lifetime -> Middleware
keeping lifetime = modifyResponse (mapResponseHeaders ((control :) . filter ((/= "Cache-Control") . fst)))
 where
  control :: Header
  control = ("Cache-Control", rule)
  rule = case lifetime of
    Forever -> "public, max-age=31536000, immutable"
    Day -> "public, max-age=86400"
    Asked -> "no-cache"

-- | Tells the browser what a page may do. It only talks to its own address, and no other
-- site puts it in a frame.
protected :: Middleware
protected = modifyResponse (mapResponseHeaders (protections <>))

protections :: ResponseHeaders
protections =
  [ ("Content-Security-Policy", policy)
  , ("Permissions-Policy", "camera=(self), geolocation=(), microphone=()")
  , ("Referrer-Policy", "no-referrer")
  , ("X-Content-Type-Options", "nosniff")
  ]
 where
  policy =
    Bytes.intercalate
      "; "
      [ "default-src 'none'"
      , "script-src 'self'"
      , "style-src 'self'"
      , "font-src 'self'"
      , "img-src 'self' data:"
      , "connect-src 'self'"
      , "worker-src 'self'"
      , "manifest-src 'self'"
      , "base-uri 'none'"
      , "form-action 'self'"
      , "frame-ancestors 'none'"
      ]
