(ns fintrack.tooling.demo
  "Fills an empty FinTrack with made-up data, always around today, through the
   site."
  (:require
   [babashka.http-client :as http]
   [clojure.data.json :as json]
   [clojure.string :as str]
   [fintrack.tooling.waiting :as waiting])
  (:import
   (java.time LocalDate YearMonth)))

(set! *warn-on-reflection* true)

(def ^:private months-of-history 5)

(def ^:private monthly
  "What repeats every month."
  [{:description "Salário" :category "salario" :direction "entrada"
    :amount_cents 520000 :day 5}
   {:description "Aluguel" :category "moradia" :direction "saida"
    :amount_cents 150000 :day 10}
   {:description "Internet" :category "contas" :direction "saida"
    :amount_cents 11990 :day 15}
   {:description "Academia" :category "saude" :direction "saida"
    :amount_cents 9900 :day 20}])

(def ^:private products
  ["Café 500g" "Arroz 1kg" "Leite 1L" "Açúcar 1kg" "Sal 1kg"])

(def ^:private purchases
  "The prices follow the order of the products."
  [{:store "Mercado Azul" :months-ago 4 :day 12
    :prices [2000 500 800 1000 300]}
   {:store "Mercado Verde" :months-ago 2 :day 14
    :prices [2400 450 900 1200 290]}
   {:store "Mercado Azul" :months-ago 1 :day 16
    :prices [2600 500 880 1100 320]}])

(defn- ask!
  "Sends a request and returns its answer, or stops telling what was refused."
  ([site
    method
    path]
   (ask! site method path nil))
  ([site
    method
    path
    body]
   (let [request          (cond-> {:method  method
                                   :uri     (str site "/api" path)
                                   :headers {"Content-Type" "application/json"}
                                   :throw   false}
                            body (assoc :body (json/write-str body)))
         {:keys [status]
          :as   answer}   (http/request request)]
     (if (<= 200 status 299)
       (some-> (not-empty (:body answer))
               (json/read-str :key-fn keyword))
       (throw (ex-info (str (str/upper-case (name method)) " " path ": "
                            (:body answer))
                       {:status status}))))))

(defn- record!
  "Records an entry and returns its identifier."
  [site entry]
  (:id (ask! site :post "/transactions" (assoc entry :note ""))))

(defn- record-monthly!
  "Records what repeats, up to the last day that already came."
  [site today entry]
  (let [{:keys [id]} (ask! site :post "/recurring" (assoc entry :note ""))]
    (doseq [back  (range months-of-history -1 -1)
            :let  [month (.minusMonths (YearMonth/from today) back)]
            :when (.isBefore (.atDay month (:day entry)) today)]
      (ask! site :post (str "/recurring/" id "/apply?month=" month)))))

(defn- check-digit
  "Returns the last digit of an access key, which checks the other ones."
  [digits]
  (let [weights (cycle (range 2 10))
        sum     (reduce + (map #(* (Character/digit ^char %1 10) %2)
                               (reverse digits)
                               weights))
        rest-of (rem sum 11)]
    (if (< rest-of 2)
      0
      (- 11 rest-of))))

(defn- access-key
  [number]
  (let [digits (format "3526121122233300018165001%09d1%08d" number number)]
    (str digits (check-digit digits))))

(defn- item
  [position product price]
  {:description      product
   :code             (str position)
   :quantity_e4      10000
   :unit             "UN"
   :unit_price_cents price
   :total_cents      price})

(defn- record-purchase!
  "Records a purchase with its coupon."
  [site today number purchase]
  (let [{:keys [store months-ago day prices]} purchase

        date  (str (.atDay (.minusMonths (YearMonth/from today) months-ago)
                           day))
        total (reduce + prices)
        id    (record! site {:description  store
                             :category     "mercado"
                             :direction    "saida"
                             :amount_cents total
                             :date         date})]
    (ask! site :put (str "/transactions/" id "/coupon")
          {:access_key  (access-key number)
           :store       store
           :date        date
           :total_cents total
           :items       (map item (range) products prices)})))

(defn- record-changes!
  "Corrects an entry and removes another, so that there is something to undo."
  [site today]
  (let [pharmacy  {:description "Farmácia" :category "saude"
                   :direction "saida" :amount_cents 4500 :date (str today)}
        corrected (record! site pharmacy)
        removed   (record! site {:description  "Jantar fora"
                                 :category     "alimentacao"
                                 :direction    "saida"
                                 :amount_cents 12800
                                 :date         (str today)})]
    (ask! site :put (str "/transactions/" corrected)
          (assoc pharmacy :amount_cents 5400 :note ""))
    (ask! site :delete (str "/transactions/" removed))))

(defn fill
  "Fills an empty platform.
   - options: the address of the `:site`"
  [options]
  (let [{:keys [site]} options
        today          (LocalDate/now)
        month          (YearMonth/from today)]
    (waiting/until-it-answers (str site "/api/months"))
    (ask! site :post "/accounts" {:name "Banco" :initial_cents 150000})
    (run! #(record-monthly! site today %) monthly)
    (doseq [[number purchase] (map vector (iterate inc 1) purchases)]
      (record-purchase! site today number purchase))
    (record! site {:description  "Cinema"
                   :category     "lazer"
                   :direction    "saida"
                   :amount_cents 6400
                   :date         (str (.atDay (.minusMonths month 1) 18))})
    (record! site {:description  "Padaria"
                   :category     "alimentacao"
                   :direction    "saida"
                   :amount_cents 2350
                   :date         (str today)})
    (record-changes! site today)
    (ask! site :put (str "/budgets/" month "/alimentacao")
          {:limit_cents 60000})
    (ask! site :post "/goals" {:name          "Viagem"
                               :kind          "compra"
                               :target_cents  600000
                               :saved_cents   120000
                               :monthly_cents 40000
                               :deadline      (str (.plusMonths month 12))})
    (println site)))
