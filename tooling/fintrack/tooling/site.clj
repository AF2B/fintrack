(ns fintrack.tooling.site
  "Brings the site that the program carries: the files that fintrack-web
   published, checked against their digest."
  (:require
   [babashka.fs :as fs]
   [babashka.http-client :as http]
   [babashka.process :as process]
   [clojure.string :as str])
  (:import
   (java.security MessageDigest)
   (java.util HexFormat)))

(set! *warn-on-reflection* true)

(def ^:private pinned
  "The version of the site, and the digest of its archive."
  "site/version")

(def ^:private folder "site/files/fintrack/site")

(defn- address-of
  [version]
  (str "https://github.com/AF2B/fintrack-web/releases/download/" version
       "/fintrack-site.tar.gz"))

(defn- digest
  [^bytes content]
  (.formatHex (HexFormat/of)
              (.digest (MessageDigest/getInstance "SHA-256") content)))

(defn- paths-of-site
  "Returns the path of every file, as a browser asks for it."
  []
  (->> (fs/glob folder "**")
       (filter fs/regular-file?)
       (map #(str "/" (fs/unixify (fs/relativize folder %))))
       sort
       vec))

(defn fetch
  "Brings the files of the site, and lists them for the program.
   - _options: nothing"
  [_options]
  (let [[version expected] (str/split (str/trim (slurp pinned)) #" ")
        archive            (:body (http/get (address-of version)
                                            {:as :bytes}))]
    (when (not= expected (digest archive))
      (throw (ex-info "The site is not the one that was pinned"
                      {:version version :expected expected})))
    (fs/delete-tree folder)
    (fs/create-dirs folder)
    (process/shell {:in archive}
                   "tar" "--extract" "--gzip" "--directory" folder)
    (spit (str folder "/index.edn") (prn-str (paths-of-site)))
    (println "site" version)))
