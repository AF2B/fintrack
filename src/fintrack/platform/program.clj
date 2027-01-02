(ns fintrack.platform.program
  "The whole platform in one program: the first word of the command chooses a
   service. Each one runs apart, and only loads what is its own."
  (:gen-class)
  (:require
   [clojure.java.io :as io]
   [clojure.string :as str]
   [fintrack.coupons.program :as coupons]
   [fintrack.gateway.program :as gateway]
   [fintrack.goals.program :as goals]
   [fintrack.ledger.program :as ledger]
   [fintrack.reporting.program :as reporting]
   [fintrack.service.program :as program]))

(def services
  "Every service, with the site in front of the gateway."
  [(update gateway/service :config vector "fintrack/platform/config.edn")
   ledger/service
   goals/service
   reporting/service
   coupons/service])

(defn version
  "Returns the version of the platform, such as v59."
  []
  (str/trim (slurp (io/resource "fintrack/platform/version"))))

(defn -main
  "Runs what the command line asks.
   - arguments: the words of the command line"
  [& arguments]
  (program/start {:version (version) :services services} arguments))
