# FinTrack

Personal finance: entries, installments, budgets, goals and the comparison
between months. This repository makes one program out of every service, and runs it.

[![Quality](https://github.com/AF2B/fintrack/actions/workflows/quality.yml/badge.svg?branch=main)](https://github.com/AF2B/fintrack/actions/workflows/quality.yml)
[![Tests](https://github.com/AF2B/fintrack/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/AF2B/fintrack/actions/workflows/test.yml)
[![Documentation](https://github.com/AF2B/fintrack/actions/workflows/docs.yml/badge.svg?branch=main)](https://github.com/AF2B/fintrack/actions/workflows/docs.yml)
[![Security](https://github.com/AF2B/fintrack/actions/workflows/security.yml/badge.svg?branch=main)](https://github.com/AF2B/fintrack/actions/workflows/security.yml)
[![Deployment](https://github.com/AF2B/fintrack/actions/workflows/deployment.yml/badge.svg?branch=main)](https://github.com/AF2B/fintrack/actions/workflows/deployment.yml)
[![Version](https://img.shields.io/github/v/tag/AF2B/fintrack?label=version)](https://github.com/AF2B/fintrack/tags)

- [What a person does with it](#what-a-person-does-with-it)
- [How it is built](#how-it-is-built)
- [Run on one machine](#run-on-one-machine)
- [Run for several people](#run-for-several-people)
- [Bring the data of an old version](#bring-the-data-of-an-old-version)
- [Update](#update)
- [Change it](#change-it)
- [Versions](#versions)

## What a person does with it

| Page | What it is for |
|---|---|
| Planilha | how much can be spent today, and the entries of a month: write one even without a network, search in it or in every month, filter, start an entry from another one, follow a subject with a `#tag` in the note, change or delete several entries at once, undo a deletion, attach a receipt, see what is due in the next 7 days, import the statement of a bank after reviewing it, close the month, save it in Excel or PDF |
| Compromissos | purchases in installments, entries that repeat every month, and the balance that the next 6 months end with |
| Contas | what the bank, the wallet and any other account have today, and transfers between them; the statements of a credit card |
| Gráficos | the balance day by day, spending by category, income against expenses |
| Metas | goals, with what to save each month and every contribution made, and a budget for each category |
| Histórico | closed months and imported files, of any bank or made by hand (`.ofx`, `.xlsx`, `.xls`, `.ods`, `.csv`), month by month and year by year |
| E se? | what a decision does to the next months before it is taken: a purchase, a new income, a recurring entry that ends or a plan paid ahead |
| Preços | what goes up among the things the person buys, item by item, beside the official inflation, and in which stores a shopping list costs less |
| Alterações | a month as it was on any day, what changed since then, and every action, to be undone |
| Ajustes | own categories, backup and restore |

## How it is built

```mermaid
flowchart TD
  person([Person]) --> login["Login proxy<br/>only for several people"]
  login -->|X-Forwarded-Email| gateway["gateway<br/>the site, and who is asking"]
  gateway -->|X-Owner-ID| ledger["ledger<br/>what moved"]
  gateway -->|X-Owner-ID| goals["goals<br/>what is planned"]
  gateway -->|X-Owner-ID| reporting["reporting<br/>PDF"]
  gateway -->|fiscal coupon| coupons["coupons<br/>items of a purchase"]
  coupons -->|public page| office["Tax office<br/>.gov.br"]
  goals -->|what was spent| ledger
  reporting -->|reads| ledger
  reporting -->|reads| goals
  ledger --> ledgerdb[("PostgreSQL<br/>ledger")]
  goals --> goalsdb[("PostgreSQL<br/>goals")]
```

On one machine there is no login proxy: the person reaches `gateway` directly.

Every box with a name of its own is the same program with another command, such as
`java -jar fintrack.jar ledger serve`. Each one runs apart, with its own limits and its own way out.

| Repository | What it does |
|---|---|
| [fintrack-web](https://github.com/AF2B/fintrack-web) | the screens. The program carries them inside |
| [fintrack-gateway](https://github.com/AF2B/fintrack-gateway) | the address that a person opens, who is asking, the way to each service, backup and restore |
| [fintrack-ledger](https://github.com/AF2B/fintrack-ledger) | entries, accounts and credit cards, categories, installments, recurring entries, closed months, prices, the changes of the last year and the simulation of decisions |
| [fintrack-goals](https://github.com/AF2B/fintrack-goals) | goals and monthly budgets |
| [fintrack-reporting](https://github.com/AF2B/fintrack-reporting) | reports in PDF |
| [fintrack-coupons](https://github.com/AF2B/fintrack-coupons) | store, day and items of a fiscal coupon |
| [fintrack-domain](https://github.com/AF2B/fintrack-domain) | money, dates and categories that the services share |

- **Services**: Clojure on Java 25, over the components of the Borba framework, which start
  in [borba-core-component](https://github.com/AF2B/borba-core-component): Pedestal for the
  routes, Integrant for the parts of each service. The data stays in PostgreSQL 18, and
  Typst draws the PDF.
- **Site**: ClojureScript with Replicant, and plain CSS, in the Borba Design System.
- **Operation**: one program for any Linux with Java 25, Docker Compose on one machine, Helm on
  Kubernetes, metrics for Prometheus and error reports to Sentry.

[ARCHITECTURE.md](ARCHITECTURE.md) explains who owns what, the rules that hold
everywhere and why each decision was taken.

### The way of a request

Seeing the budgets of a month goes through every layer. The gateway is the last one
that knows the address of the person.

```mermaid
%%{init: {"sequence": {"actorMargin": 15, "width": 120, "mirrorActors": false}}}%%
sequenceDiagram
  actor P as Person
  participant G as gateway
  participant O as goals
  participant L as ledger
  P->>G: GET /api/budgets/2026-12
  G->>G: finds the owner,<br/>drops cookies and address
  G->>O: X-Owner-ID, X-Request-ID
  par at the same time
    O->>O: limits, from<br/>its database
  and
    O->>L: categories
    L-->>O: every category
  and
    O->>L: entries of the month
    L-->>O: spending by category
  end
  O-->>P: limit, spent and what is left
```

### A restore

A backup has a part of the ledger and a part of the goals. A restore changes both or
none.

```mermaid
flowchart TD
  file([File sent by the person]) --> check{{"Do both services<br/>accept their part?"}}
  check -->|no| refused["Nothing changes<br/>the answer says what to fix"]
  check -->|yes| keep[Keep what the ledger has now]
  keep --> ledger[Write the ledger]
  ledger --> goals{{"Write the goals"}}
  goals -->|done| done([Everything restored])
  goals -->|failed| undo[Put the ledger back]
  undo --> failed(["Error<br/>the data is the one from before"])
```

## Run on one machine

It needs Docker. The program comes ready from the
[releases](https://github.com/AF2B/fintrack/releases), and its digest is checked.

```bash
make run       # http://localhost:8000
make smoke     # asks every service for something
make demo      # http://localhost:8010, a copy to try things on
```

There is no login: the address opens on this machine only, and gives the data only
to `localhost` or to an IP address. The data stays in the Docker volume
`fintrack_data`, and `make stop` keeps it. `make backup` saves everything in a file,
which the page Ajustes restores. `make` lists every target.

The five services take about 700 MB of memory, and answer some 5 seconds after the start.

`make demo` never touches that data. It starts a second copy with made-up months,
coupons, a goal and something to undo, always from zero. `make demo-stop` throws it away.

## Run for several people

The chart puts the platform in Kubernetes behind a Google login. Each person sees
only what is theirs, or what is of their family.

The pages of the login are in `chart/login`, with the brand. Before the login, only the
fonts, the icons and the manifest of the site are open: they are the same for everyone.

A phone that installs the site from this address opens it without a network too. Opening it
by a plain `http` address of the local network does not: browsers only keep a site that
came from `https` or from `localhost`.

1. Send the image: `make publish REGISTRY=registry.example.com/fintrack`.
2. Create two PostgreSQL databases, one for the ledger and one for the goals.
3. Create an OAuth client at Google with the return address
   `https://<host>/oauth2/callback`.
4. Create the secrets, in the namespace `fintrack`. They never go into a file of this
   repository:

   | Secret | Keys |
   |---|---|
   | `fintrack-ledger-database` | `url` |
   | `fintrack-goals-database` | `url` |
   | `fintrack-login` | `client-id`, `client-secret`, `cookie-secret` (32 random characters), `emails` (who may sign in, one per line). Optional: `families` |
   | `fintrack-tls` | the certificate of the host |
   | `fintrack-sentry` | `dsn`. Optional: only with `--set sentrySecret=fintrack-sentry`, to report errors |

   Each line of `families` is a family that shares the same data, as in
   `ana@example.com, bia@example.com`. The first one is the holder: the others see the
   data of the holder in place of their own, which stay kept. All of them must also be
   in `emails`. After a change, run
   `kubectl --namespace fintrack rollout restart deployment/gateway`.

5. Install:

   ```bash
   helm upgrade --install fintrack chart --namespace fintrack \
     --set host=fintrack.example.com --set imageRegistry=registry.example.com/fintrack
   ```

The network of the cluster **must enforce network policies**: without them, any
pod can reach the gateway and claim to be anyone.

## Bring the data of an old version

The old versions kept everything in the browser. Their code stays on GitLab, only
as a reference: [the first one](https://gitlab.com/andre.borbaaf2b/fintrack), in
Clojure and ClojureScript, and
[the second one](https://gitlab.com/andre.borbaaf2b/fintrack-platform), in OCaml and
React.

1. In the old application, save a backup. The file ends in `.edn` or `.json`.
2. In this one, open Ajustes, choose Restaurar backup and send the file.

The restore replaces what is there, and tells how many drafts, rows without an
amount, were left out.

## Update

1. Save a backup with `make backup`.
2. Bring the new version of this repository: `git pull`.
3. Run `make run smoke`. The ledger and the goals apply their own migrations before they
   start, and the data stays.

## Change it

It needs Java 25, the [Clojure CLI](https://clojure.org/guides/install_clojure) and
[Babashka](https://babashka.org).

```bash
make install   # brings the site, the dependencies and the tools
make test
make build     # the program, in dist/
make check     # what a change must pass before a push
```

The program is made of the services that `deps.edn` pins and of the site that
`site/version` pins, with its digest. To bring a new version of one of them, change its
number there. To publish the platform:

1. Raise the version in `resources/fintrack/platform/version` and both versions in
   `chart/Chart.yaml`: `make check` refuses them when they differ.
2. Merge, and push a tag with the same number, such as `v54`.

The tag starts the pipeline `release`, and nothing else does. It builds the program, runs
the whole platform with it, asks every service for something, and only then publishes it.

## Versions

Tags are `v1`, `v2`, `v3`... Each one is a set of services tested together.
[CHANGELOG.md](CHANGELOG.md) says what each one brought.
