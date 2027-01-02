(ns fintrack.platform.site-test
  "The site in front of the whole gateway, over HTTP."
  (:require
   [clojure.string :as str]
   [clojure.test :refer [are deftest is testing]]
   [fintrack.platform.program :as program]
   [fintrack.platform.site :as site]
   [fintrack.service.testing :as testing]))

(def ^:private gone "http://127.0.0.1:1")

(defn- with-site
  "Runs a scenario with a small site in front of the gateway. Behind it, no
   service answers."
  [scenario]
  (testing/serving {:source      (:config (first program/services))
                    :environment {"IDENTITY_MODE" "single"
                                  "LEDGER_URL"    gone
                                  "GOALS_URL"     gone
                                  "REPORTING_URL" gone
                                  "COUPONS_URL"   gone}
                    :change      #(assoc-in % [:ig/system
                                               :fintrack.platform/site
                                               :folder]
                                            "fintrack/example-site")}
                   (fn [running]
                     (scenario (partial testing/ask
                                        (select-keys running [:address]))))))

(defn- header
  [reply title]
  (get-in reply [:headers title]))

(deftest every-address-has-who-answers-it
  (let [known? #{"/index.html" "/sw.js" "/assets/main-1.js"}]
    (are [uri expected] (= expected (site/destination known? uri))
      "/"                   [:file "/index.html"]
      "/historico"          [:file "/index.html"]
      "/metas/qualquer"     [:file "/index.html"]
      "/apis"               [:file "/index.html"]
      "/sw.js"              [:file "/sw.js"]
      "/assets/main-1.js"   [:file "/assets/main-1.js"]
      "/assets/main-0.js"   [:nothing]
      "/api"                [:gateway "/"]
      "/api/months"         [:gateway "/months"]
      "/api/goals/a%2Fb"    [:gateway "/goals/a%2Fb"]
      "/api/assets/main.js" [:gateway "/assets/main.js"]
      "/healthz"            [:gateway "/healthz"]
      "/readyz"             [:gateway "/readyz"])))

(deftest the-site-opens-at-every-page
  (with-site
    (fn [ask]
      (doseq [path ["/" "/historico" "/metas/qualquer?x=1"]]
        (let [reply (ask :get path)]
          (is (= [200 "<!doctype html><title>FinTrack</title>"]
                 [(:status reply) (testing/text reply)]))
          (is (= "text/html;charset=utf-8" (header reply "content-type")))
          (is (= "no-cache" (header reply "cache-control"))))))))

(deftest a-browser-keeps-what-does-not-change
  (with-site
    (fn [ask]
      (are [path expected] (= expected (header (ask :get path)
                                               "cache-control"))
        "/assets/main-1.js" "public, max-age=31536000, immutable"
        "/fonts/Inter.ttf"  "public, max-age=86400"
        "/assets/main-0.js" "no-cache")
      (is (= 404 (:status (ask :get "/assets/main-0.js"))))
      (testing "and does not receive it again"
        (let [tag (header (ask :get "/") "etag")]
          (is (= 304 (:status (ask :get "/" nil {"If-None-Match" tag}))))
          (is (= 200 (:status (ask :get "/" nil
                                   {"If-None-Match" "\"other\""})))))))))

(deftest the-gateway-is-below-a-prefix
  (with-site
    (fn [ask]
      (is (= 204 (:status (ask :get "/healthz"))))
      (is (= 200 (:status (ask :get "/api/session"))))
      (is (= [502 "service_unavailable"]
             (testing/refusal (ask :get "/api/months"))))
      (is (= [404 "not_found"] (testing/refusal (ask :get "/api/nothing"))))
      (is (= 404 (:status (ask :get "/api")))))))

(deftest every-answer-tells-the-browser-what-it-may-do
  (with-site
    (fn [ask]
      (doseq [path ["/" "/assets/main-1.js" "/assets/main-0.js" "/api/session"
                    "/api/months" "/api/nothing"]]
        (let [reply (ask :get path)]
          (is (= "nosniff" (header reply "x-content-type-options")) path)
          (is (= "no-referrer" (header reply "referrer-policy")) path)
          (is (str/starts-with? (str (header reply "content-security-policy"))
                                "default-src 'none'")
              path))))))

(deftest a-text-is-compressed-for-who-accepts-it
  (with-site
    (fn [ask]
      (let [compressed {"Accept-Encoding" "gzip"}
            script     (ask :get "/assets/main-1.js" nil compressed)
            tag        (header script "etag")]
        (is (= "gzip" (header script "content-encoding")))
        (is (< (alength ^bytes (:body script)) 200))
        (is (= 304 (:status (ask :get "/assets/main-1.js" nil
                                 (assoc compressed "If-None-Match" tag))))))
      (is (nil? (header (ask :get "/assets/main-1.js") "content-encoding"))))))

(deftest a-file-is-only-read
  (with-site
    (fn [ask]
      (is (= [200 0] ((juxt :status (comp count :body)) (ask :head "/"))))
      (is (= 405 (:status (ask :post "/" {})))))))

(deftest a-file-of-an-unknown-type-stops-the-program
  (is (thrown-with-msg? Exception
                        #"unknown type: /notes.txt"
                        (site/read-files "fintrack/wrong-site"))))
