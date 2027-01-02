(ns fintrack.tooling.program
  "Puts together what is published: the program, and beside it what the reports
   need, which is Typst and the fonts."
  (:require
   [babashka.fs :as fs]
   [babashka.process :as process]
   [clojure.string :as str]))

(set! *warn-on-reflection* true)

(def ^:private reporting
  "Where the sources of the service of the reports are, among the ones of every
   dependency. It pins the version of Typst and has the fonts."
  #".*/fintrack-reporting/[0-9a-f]+(?=/src$)")

(defn- folder-of-reporting
  []
  (let [paths (str/split (str/trim (:out (process/shell {:out :string}
                                                        "clojure" "-Spath")))
                         #":")]
    (or (some #(re-find reporting %) paths)
        (throw (ex-info "The service of the reports is not a dependency" {})))))

(defn build
  "Builds everything into a folder.
   - options: the `:folder` and the `:version`"
  [options]
  (let [{:keys [folder version]} options
        source                   (folder-of-reporting)]
    (fs/create-dirs (fs/path folder "fonts"))
    (process/shell {:extra-env {"APP_VERSION" version}}
                   "clojure" "-T:build" "uber")
    (fs/copy "target/fintrack.jar" folder {:replace-existing true})
    (fs/copy "LICENSE" folder {:replace-existing true})
    (process/shell (str source "/scripts/install-typst.sh") folder)
    (run! #(fs/copy % (fs/path folder "fonts") {:replace-existing true})
          (fs/list-dir (fs/path source "fonts")))
    (println folder)))
