(ns fintrack.tooling.waiting
  "Waits for a platform that is starting."
  (:require
   [babashka.http-client :as http])
  (:import
   (java.io IOException)))

(set! *warn-on-reflection* true)

(def ^:private attempts 60)
(def ^:private pause-ms 1000)

(defn- answer-of
  [address]
  (try
    (let [{:keys [status body]} (http/get address {:throw false})]
      (when (= 200 status)
        body))
    (catch IOException _
      ;; It does not listen yet.
      nil)))

(defn until-it-answers
  "Returns the body of an address, once it answers with a success.
   - address: the address"
  [address]
  (loop [left attempts]
    (or (answer-of address)
        (if (pos? left)
          (do (Thread/sleep (long pause-ms))
              (recur (dec left)))
          (throw (ex-info (str "nothing answers at " address) {}))))))
