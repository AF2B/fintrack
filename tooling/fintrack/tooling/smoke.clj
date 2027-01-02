(ns fintrack.tooling.smoke
  "Asks every service for something, through the site. It changes nothing."
  (:require
   [babashka.http-client :as http]
   [clojure.data.json :as json]
   [clojure.string :as str]
   [fintrack.tooling.waiting :as waiting]))

(set! *warn-on-reflection* true)

(def ^:private longest-answer-ms 60000)

(defn- expectations
  "Pairs of a path and a text that its answer has."
  [month]
  [["/" "<title>FinTrack</title>"]
   ["/historico" "<title>FinTrack</title>"]
   ["/api/session" "email"]
   [(str "/api/transactions?month=" month) "summary"]
   ["/api/goals" "summary"]
   ["/api/months/forecast" "starting_cents"]
   ["/api/accounts" "["]
   ["/api/transfers" "["]
   ["/api/transactions/upcoming" "expenses"]
   ["/api/transactions/prices" "basket"]
   [(str "/api/budgets/" month) month]
   [(str "/api/reports/months/" month) "%PDF"]
   ["/api/reports/history" "%PDF"]
   ["/api/backup" "fintrack-backup"]])

(defn- expect
  "Returns whether the answer of a path is a success with a text, and tells it."
  [site [path expected]]
  (let [{:keys [status body]} (http/get (str site path)
                                        {:as      :bytes
                                         :timeout longest-answer-ms
                                         :throw   false})
        good? (and (= 200 status)
                   (str/includes? (String. ^bytes body "ISO-8859-1") expected))]
    (println (if good? "ok  " "FAIL") path)
    good?))

(defn run
  "Asks for everything, and fails when an answer is not the expected one.
   - options: the address of the `:site`"
  [options]
  (let [{:keys [site]} options
        month          (-> (waiting/until-it-answers (str site "/api/months"))
                           (json/read-str :key-fn keyword)
                           :current)]
    (when-not (every? true? (mapv #(expect site %) (expectations month)))
      (System/exit 1))))
