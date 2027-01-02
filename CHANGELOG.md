# Changelog

What each version brought. The newest one comes first.

## v59 (2027-01-02)

- Every service and the site are written in Clojure and ClojureScript, over the Borba framework. The pages, the routes, the files and the tables are the same: it opens the data that v58 left, and a backup of one is restored in the other
- Each service has a limit of memory on one machine too. The five of them take about 700 MB, more than in v58, since each one runs on Java
- The program needs Java 25: the image already has it

## v58 (2027-01-01)

- `make demo` starts a copy full of made-up data in one command, apart from the real one

## v57 (2027-01-01)

- The sheet of the month opens with how much can be spent today without any day until the next income going below zero
- Prices tells the inflation of the person beside the official one, and the products behind it
- Prices tells in which store a shopping list costs less, or how to divide it between two
- Any month can be seen as it was on any day, and any action of the last year can be undone. The changes are kept from this version on
- The site opens without a network and takes new entries, which are sent later and recorded once

## v56 (2026-12-31)

- A file above the limit is always answered with its reason: before, the connection could break and the person saw a network error
- A restart of the database is not noticed by who uses the application
- A restore takes a third of the memory: a file of 55 MB used 790 MB, more than the gateway has in a cluster, and now uses 267 MB
- A backup is never delivered when the answer of a service was cut
- A program that cannot start tells the reason in one line

## v55 (2026-12-31)

- The program of a version is attached to its release: v54 has none, because its build failed

## v54 (2026-12-31)

- The whole platform is one program for any Linux, with the site inside, ready to download from the release
- Every service is written in Haskell and the site in PureScript, with the same pages, the same addresses and the same data
- One image and one version in place of six, and no nginx between a person and the data
- Five pipelines check a change, and one more publishes the program when a tag arrives

## v53 (2026-12-26)

- Total to pay a statement comes from the ledger

## v52 (2026-12-26)

- Login beside a picture of the product

## v51 (2026-12-26)

- Simulator, coupons and statement review fixed

## v50 (2026-12-26)

- Recurring entries start in the month the person chose

## v49 (2026-12-26)

- Decision simulator and fiscal coupons

## v48 (2026-12-26)

- Fixes of the ledger and of the site

## v47 (2026-12-26)

- Break long words instead of scrolling the page sideways

## v46 (2026-12-26)

- Accept every backup that the platform writes

## v45 (2026-12-26)

- Show what the recurring entries add up to

## v44 (2026-12-26)

- Correct a recorded transfer

## v43 (2026-12-26)

- Suggest the category while an entry is written

## v42 (2026-12-26)

- Show what changed since the month before

## v41 (2026-12-26)

- Suggest the category that a store has most often

## v40 (2026-12-26)

- Keep equal entries of different accounts in an import

## v39 (2026-12-26)

- Show the usual spending while a budget is chosen

## v38 (2026-12-26)

- Show the totals of the budgets

## v37 (2026-12-26)

- Create the accounts of a file while reviewing it

## v36 (2026-12-26)

- Show the entries of each card statement

## v35 (2026-12-26)

- Repeat an entry every month from its window

## v34 (2026-12-26)

- Open the entries of a category and find what has no account

## v33 (2026-12-26)

- Show and take back the contributions of a goal

## v32 (2026-12-26)

- Search every month and copy entries

## v31 (2026-12-26)

- Import the account of each entry and keep due goals in time

## v30 (2026-12-26)

- Bring the corrected services to the platform

## v29 (2026-12-26)

- Screens that add up the whole history answer faster

## v28 (2026-12-25)

- Income is never taken for spending

## v27 (2026-12-25)

- Statements of more banks and cards are read

## v26 (2026-12-25)

- Restores are whole, and more statements are read

## v25 (2026-12-25)

- Older debt of a card is no longer hidden

## v24 (2026-12-25)

- Scheduled payments count, and every table fits a phone

## v23 (2026-12-25)

- The entries fit small screens

## v22 (2026-12-25)

- Entries with the same description are told apart

## v21 (2026-12-25)

- Overdue statements stay until they are paid

## v20 (2026-12-25)

- The account wherever an entry is read

## v19 (2026-12-25)

- Statements that are about to be due

## v18 (2026-12-25)

- Families that share the same data

## v17 (2026-12-25)

- Receipts of the entries

## v16 (2026-12-25)

- Statements of a credit card

## v15 (2026-12-25)

- Accounts and transfers

## v14 (2026-12-25)

- Tags

## v13 (2026-12-25)

- Change several entries at once

## v12 (2026-12-25)

- Pages of our own before the login

## v11 (2026-12-25)

- Review of statements, forecast and undo

## v10 (2026-12-25)

- Import any spreadsheet and offer 22 built-in categories

## v9 (2026-12-25)

- Keep the focus near a line that was removed

## v8 (2026-12-25)

- Restore old drafts and send corrected files again

## v7 (2026-12-25)

- Refuse unknown names, search without accents and take back exported files

## v6 (2026-12-25)

- Plan the next month, and act once

## v5 (2026-12-25)

- Saving twice creates once

## v4 (2026-12-25)

- Services with the fixes of the first review

## v3 (2026-12-25)

- - Site v13, with the visual fixes

## v2 (2026-12-25)

- - Helm chart with a login and closed network

## v1 (2026-12-25)

- - The whole platform on one machine

