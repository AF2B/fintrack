# FinTrack

Personal finance: entries, installments, budgets, goals and the comparison
between months. This repository runs the whole platform; each service has its own.

```mermaid
flowchart LR
  person([Person]) --> web
  web --> gateway
  gateway --> ledger & goals & reporting
  goals --> ledger
  reporting --> ledger & goals
  ledger --> ledgerdb[(ledger)]
  goals --> goalsdb[(goals)]
```

| Repository | What it does |
|---|---|
| [fintrack-web](https://github.com/AF2B/fintrack-web) | the screens, and the address that a person opens |
| [fintrack-gateway](https://github.com/AF2B/fintrack-gateway) | who is asking, the way to each service, backup and restore |
| [fintrack-ledger](https://github.com/AF2B/fintrack-ledger) | entries, categories, installments, recurring entries and closed months |
| [fintrack-goals](https://github.com/AF2B/fintrack-goals) | goals and monthly budgets |
| [fintrack-reporting](https://github.com/AF2B/fintrack-reporting) | reports in PDF |
| [fintrack-domain](https://github.com/AF2B/fintrack-domain) | money, dates and categories that the services share |

## Run on one machine

It needs Docker, Node and pnpm, and read access to the private repository of the
design system.

```bash
make install   # brings the versions in the file "versions" and builds the images
make run       # http://localhost:8000
make test      # asks every service for something
```

There is no login: the address opens on this machine only. The data stays in the
Docker volume `fintrack_data`, and `make stop` keeps it. `make backup` saves
everything in a file, which the page Ajustes restores.

## Bring the data of an old version

The old versions kept everything in the browser.

1. In the old application, save a backup. The file ends in `.edn` or `.json`.
2. In this one, open Ajustes, choose Restaurar backup and send the file.

The restore replaces what is there, and tells how many drafts, rows without an
amount, were left out.

## Update

Change the numbers in `versions`, then run `make install run test`. Every service
applies its own migrations before it starts.

## Versions

Tags are `v1`, `v2`, `v3`...
