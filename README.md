# FinTrack

Personal finance: entries, installments, budgets, goals and the comparison
between months. This repository runs the whole platform; each service has its own.

[![CI](https://github.com/AF2B/fintrack/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/AF2B/fintrack/actions/workflows/ci.yml)
[![Version](https://img.shields.io/github/v/tag/AF2B/fintrack?label=version)](https://github.com/AF2B/fintrack/tags)

- [What a person does with it](#what-a-person-does-with-it)
- [How it is built](#how-it-is-built)
- [Run on one machine](#run-on-one-machine)
- [Run for several people](#run-for-several-people)
- [Bring the data of an old version](#bring-the-data-of-an-old-version)
- [Update](#update)
- [Versions](#versions)

## What a person does with it

| Page | What it is for |
|---|---|
| Planilha | the entries of a month: search in it or in every month, filter, start an entry from another one, follow a subject with a `#tag` in the note, change or delete several entries at once, undo a deletion, attach a receipt, see what is due in the next 7 days, import the statement of a bank after reviewing it, close the month, save it in Excel or PDF |
| Compromissos | purchases in installments, entries that repeat every month, and the balance that the next 6 months end with |
| Contas | what the bank, the wallet and any other account have today, and transfers between them; the statements of a credit card |
| Gráficos | the balance day by day, spending by category, income against expenses |
| Metas | goals, with what to save each month and every contribution made, and a budget for each category |
| Histórico | closed months and imported files, of any bank or made by hand (`.ofx`, `.xlsx`, `.xls`, `.ods`, `.csv`), month by month and year by year |
| E se? | what a decision does to the next months before it is taken: a purchase, a new income, a recurring entry that ends or a plan paid ahead |
| Preços | what goes up among the things the person buys, item by item, and where each one is cheaper |
| Ajustes | own categories, backup and restore |

## How it is built

```mermaid
flowchart TD
  person([Person]) --> login["Login proxy<br/>only for several people"]
  login -->|X-Forwarded-Email| web["web<br/>site and nginx"]
  web -->|/api| gateway["gateway<br/>who is asking"]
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

On one machine there is no login proxy: the person reaches `web` directly.

| Repository | What it does |
|---|---|
| [fintrack-web](https://github.com/AF2B/fintrack-web) | the screens, and the address that a person opens |
| [fintrack-gateway](https://github.com/AF2B/fintrack-gateway) | who is asking, the way to each service, backup and restore |
| [fintrack-ledger](https://github.com/AF2B/fintrack-ledger) | entries, accounts and credit cards, categories, installments, recurring entries, closed months, prices and the simulation of decisions |
| [fintrack-goals](https://github.com/AF2B/fintrack-goals) | goals and monthly budgets |
| [fintrack-reporting](https://github.com/AF2B/fintrack-reporting) | reports in PDF |
| [fintrack-coupons](https://github.com/AF2B/fintrack-coupons) | store, day and items of a fiscal coupon |
| [fintrack-domain](https://github.com/AF2B/fintrack-domain) | money, dates and categories that the services share |

- **Services**: Go, PostgreSQL 18 with `pgx`, Cobra, Viper and logrus. Typst draws
  the PDF.
- **Site**: React 18 and TypeScript, with Vite, TanStack Router, TanStack Query,
  Zustand and CSS Modules, in the Borba Design System.
- **Operation**: Docker Compose on one machine, Helm on Kubernetes, metrics for
  Prometheus and error reports to Sentry.

[ARCHITECTURE.md](ARCHITECTURE.md) explains who owns what, the rules that hold
everywhere and why each decision was taken.

### The way of a request

Seeing the budgets of a month goes through every layer. The gateway is the last one
that knows the address of the person.

```mermaid
%%{init: {"sequence": {"actorMargin": 15, "width": 120, "mirrorActors": false}}}%%
sequenceDiagram
  actor P as Person
  participant W as web
  participant G as gateway
  participant O as goals
  participant L as ledger
  P->>W: GET /api/budgets/2026-12
  W->>G: GET /budgets/2026-12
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

It needs Docker, Node and pnpm, and read access to the private repository of the
design system.

```bash
make install   # brings the versions in the file "versions" and builds the images
make run       # http://localhost:8000
make test      # asks every service for something
```

There is no login: the address opens on this machine only, and gives the data only
to `localhost` or to an IP address. The data stays in the Docker volume
`fintrack_data`, and `make stop` keeps it. `make backup` saves everything in a file,
which the page Ajustes restores. `make` lists every target.

## Run for several people

The chart puts the platform in Kubernetes behind a Google login. Each person sees
only what is theirs, or what is of their family.

The pages of the login are in `chart/login`, with the brand. Before the login, only the
fonts, the icons and the manifest of the site are open: they are the same for everyone.

1. Send the images: `make publish REGISTRY=registry.example.com/fintrack`.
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
3. Run `make install run test`. Every service applies its own migrations before it
   starts, and the data stays.

To publish a new version of a service, change its number in `versions` and in
`chart/values.yaml`: `make check` refuses the two when they differ.

## Versions

Tags are `v1`, `v2`, `v3`... Each one is a set of services tested together, and the
file `versions` says which.
