(ns fintrack.platform.site
  "Shows the site, and sends what is below /api to the gateway: for a browser,
   all of it is one address."
  (:require
   [clojure.edn :as edn]
   [clojure.java.io :as io]
   [clojure.string :as str]
   [integrant.core :as ig])
  (:import
   (java.io InputStream)
   (java.security MessageDigest)
   (java.util HexFormat)
   (org.eclipse.jetty.server Server)
   (org.eclipse.jetty.server.handler.gzip GzipHandler)))

(set! *warn-on-reflection* true)

(def ^:private gateway-prefix "/api")
(def ^:private page "/index.html")
(def ^:private assets "/assets/")
(def ^:private fonts "/fonts/")

(def ^:private gateway-paths
  "What an orchestrator asks, which is about the gateway."
  #{"/healthz" "/readyz"})

;; The files

(def ^:private extension->type
  {"css"  "text/css; charset=utf-8"
   "html" "text/html; charset=utf-8"
   "js"   "text/javascript; charset=utf-8"
   "json" "application/json"
   "png"  "image/png"
   "svg"  "image/svg+xml"
   "ttf"  "font/ttf"})

(defn- type-of
  "Returns the media type of a file. One that nobody knows is a defect of the
   build, and stops the program."
  [path]
  (let [extension (subs path (inc (str/last-index-of path ".")))]
    (or (extension->type extension)
        (throw (ex-info (str "a file of the site has an unknown type: " path)
                        {:error ::unknown-type
                         :path  path})))))

(defn- tag-of
  "Returns what tells a content from another one."
  [^bytes content]
  (let [hashing (MessageDigest/getInstance "SHA-256")]
    (str "\"" (.formatHex (HexFormat/of) (.digest hashing content)) "\"")))

(defn- lifetime-of
  "Tells for how long a browser may use a file without asking again."
  [path]
  (cond
    ;; The name changes with the content.
    (str/starts-with? path assets) "public, max-age=31536000, immutable"
    (str/starts-with? path fonts)  "public, max-age=86400"
    :else                          "no-cache"))

(defn- read-file
  [folder path]
  (with-open [^InputStream source (io/input-stream
                                   (io/resource (str folder path)))]
    (let [content (.readAllBytes source)]
      {:content content
       :headers {"Cache-Control" (lifetime-of path)
                 "Content-Type"  (type-of path)
                 "ETag"          (tag-of content)}})))

(defn read-files
  "Reads the files of a site into the memory. Returns a map from the path of
   each one, such as /assets/main.js, to its :content and its :headers.
   - folder: the resource where they are, with the list of them in index.edn"
  [folder]
  (into {}
        (map (juxt identity #(read-file folder %)))
        (edn/read-string (slurp (io/resource (str folder "/index.edn"))))))

;; The addresses

(defn destination
  "Returns what answers an address: [:gateway path], with the path as the
   gateway knows it, [:file path] or [:nothing].
   - known?: whether the site has a file with a path
   - uri: the path that the browser asked for"
  [known? uri]
  (cond
    (= gateway-prefix uri)
    [:gateway "/"]

    (str/starts-with? uri (str gateway-prefix "/"))
    [:gateway (subs uri (count gateway-prefix))]

    (gateway-paths uri)
    [:gateway uri]

    (known? uri)
    [:file uri]

    ;; A browser with an older page asks for a file that is gone: a page is no
    ;; answer.
    (str/starts-with? uri assets)
    [:nothing]

    ;; The site itself knows its pages.
    :else
    [:file page]))

;; The answers

(def ^:private protections
  "Tells the browser what a page may do. It only talks to its own address, and
   no other site puts it in a frame."
  {"Content-Security-Policy" (str/join "; "
                                       ["default-src 'none'"
                                        "script-src 'self'"
                                        "style-src 'self'"
                                        "font-src 'self'"
                                        "img-src 'self' data:"
                                        "connect-src 'self'"
                                        "worker-src 'self'"
                                        "manifest-src 'self'"
                                        "base-uri 'none'"
                                        "form-action 'self'"
                                        "frame-ancestors 'none'"])
   "Permissions-Policy"      "camera=(self), geolocation=(), microphone=()"
   "Referrer-Policy"         "no-referrer"
   "X-Content-Type-Options"  "nosniff"})

(def ^:private nothing-there
  {:status  404
   :headers {"Cache-Control" "no-cache"}
   :body    ""})

(def ^:private only-reading
  {:status  405
   :headers {"Allow"         "GET, HEAD"
             "Cache-Control" "no-cache"}
   :body    ""})

(defn- shown
  "Answers with a file, or tells the browser that the one it has is the same."
  [{:keys [content headers]} request]
  (let [known (get-in request [:headers "if-none-match"])]
    (cond
      (not (contains? #{:get :head} (:request-method request)))
      only-reading

      (and known (str/includes? known (get headers "ETag")))
      {:status 304 :headers headers}

      :else
      {:status 200 :headers headers :body content})))

(defn interceptor
  "Returns the interceptor that answers with the site, and that lets what is
   for the gateway go on, with the address that the gateway knows.
   - files: the files, as `read-files` returns them"
  [files]
  {:name  ::site
   :enter (fn [{:keys [request]
                :as   ctx}]
            (let [[answers path] (destination #(contains? files %)
                                              (:uri request))]
              ;; No default: an unknown destination is a defect and must fail.
              (case answers
                :gateway (update ctx :request assoc :uri path :path-info path)
                :file    (assoc ctx :response (shown (files path) request))
                :nothing (assoc ctx :response nothing-there))))
   :leave (fn [ctx]
            (update-in ctx [:response :headers] #(merge % protections)))})

(defmethod ig/init-key :fintrack.platform/site
  [_ {:keys [folder inside]}]
  (into [(interceptor (read-files folder))] inside))

;; Compression

(def ^:private compressed-types
  "What gets smaller. A picture and a PDF are already compressed."
  (into-array String
              ["text/html" "text/css" "text/javascript" "image/svg+xml"
               "font/ttf" "application/json" "application/problem+json"]))

(defn- compress!
  "Compresses the answers of a server for who accepts it."
  [^Server server]
  (.setDefaultHandler server
                      (doto (GzipHandler. (.getDefaultHandler server))
                        (.setIncludedMimeTypes compressed-types)))
  server)

(defmethod ig/init-key :fintrack.platform/jetty
  [_ {:keys [inside]}]
  (update inside :configurator #(comp compress! %)))
