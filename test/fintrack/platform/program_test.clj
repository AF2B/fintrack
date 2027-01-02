(ns fintrack.platform.program-test
  (:require
   [clojure.java.io :as io]
   [clojure.set :as set]
   [clojure.string :as str]
   [clojure.test :refer [are deftest is]]
   [fintrack.platform.program :as program]
   [fintrack.service.program :as service]
   [fintrack.service.settings :as settings]))

(defn- run
  "Returns the exit status of a command and what it wrote."
  [& arguments]
  (let [written (java.io.StringWriter.)
        status  (binding [*out* written
                          *err* written]
                  (service/run {:version  (program/version)
                                :services program/services}
                               arguments
                               {}))]
    [status (str written)]))

(deftest the-version-is-a-number-after-a-letter
  (is (re-matches #"v[0-9]+" (program/version)))
  (is (= [0 (str (program/version) "\n")] (run "version"))))

(deftest the-program-tells-how-to-use-it
  (let [[status text] (run "help")]
    (is (= 0 status))
    (doseq [{service-name :name} program/services]
      (is (str/includes? text service-name)))))

(deftest a-wrong-command-is-refused
  (are [words] (= 2 (first (apply run words)))
    ["nobody" "serve"]
    ["ledger"]
    ["ledger" "fly"]
    ["ledger" "serve" "now"]))

(defn- loaded
  "The namespaces that the configuration of a service loads."
  [{:keys [config]}]
  (:service/namespaces (settings/read-config {} config)))

(defn- compiled
  "The namespaces that the build compiles."
  []
  (let [[_ _ _ [_ & required]]
        (read-string (slurp (io/resource "fintrack/platform/compiled.clj")))]
    (set (map first required))))

(deftest everything-that-a-service-loads-is-compiled
  (is (empty? (set/difference (set (mapcat loaded program/services))
                              (compiled)))))
