# Architecture

## Who owns what

- **ledger** owns every amount that moved. Nobody else writes an entry, and the
  totals of a month are calculated here only.
- **goals** owns goals and budget limits. What was spent comes from the ledger at
  the moment of the question, so the two never disagree.
- **reporting** owns nothing: it asks the other two and draws a PDF.
- **coupons** owns nothing: it opens the page of a fiscal coupon at the tax office and
  returns the items. It is the only service that reaches the internet, and it never sees
  who is asking beyond the owner. The ledger keeps the items.
- **gateway** owns the identity of who asks. It also joins the parts of a backup, and
  hands the site to the browser.
- **the site** shows what the services answer. It never calculates money.

The ledger and the goals have a database each, with a user of its own. The other
services keep nothing.

## Identity

A login proxy authenticates the person and sends the address in
`X-Forwarded-Email`. The gateway turns it into an owner, a UUID derived from the
address, and sends only that to the services in `X-Owner-ID`. No service stores or
logs the address.

A family shares one owner. The list of families is a setting, `FAMILIES`, so only who
runs the platform decides who sees what. Leaving a family brings back the data that
the person had before.

So each layer must be out of reach of whoever is not the layer before it. In the
compose, networks do it; in Kubernetes, network policies.

On one machine there is no proxy: the gateway serves a single owner
(`IDENTITY_MODE=single`), and the site opens for that machine only. It answers to
`localhost` and to an address, never to another name: a page on the internet could
point its own name at this machine and read the data.

## Rules that hold everywhere

- Money is a whole number of cents. A division gives the remainder to the last
  part, so the parts always add up to the whole.
- A closed month does not change until a person opens it again.
- An import and a restore write everything or nothing. The answer names every
  line to fix, and never repeats what is in it.
- A receipt is told by its content, never by its name. All the receipts of an owner
  have a limit, so that the backup of everything still fits in one request.
- A transfer between accounts, such as the payment of a credit card, is neither income
  nor expense.
- A contribution to a goal carries an identifier: sending it again changes nothing.
- A fiscal coupon belongs to one entry. The page of the tax office may tell who bought it:
  that is never returned, kept or logged.
- An error has a stable `code`. The text that a person reads is in the site.

## A restore that touches two services

The gateway first asks both to check their part, with nothing written. Then it
writes one after the other, and puts the first one back if the second one fails.

## Decisions

| Decision | Why | Instead of |
|---|---|---|
| PostgreSQL per service | the data survives the browser and follows the person | everything in `localStorage`, as the old versions did |
| The site and the API at one address | one login protects both, and no request crosses sites | two addresses with CORS |
| One program with every service | one file to download, one version to know and one image to update | an image and a version for each |
| The program keeps what Java learns from loading it, inside the image | a service starts in 1.1 s in place of 1.8 s, and takes half of the memory | compiling it to native code |
| Each service still runs apart | the reader of the internet never shares a process with the data, and each one has its own limits | one process for all |
| `deps.edn` and `site/version` pin every part | the platform is tested as a set | always the latest of each |
| The gateway hands out the site | one process less between a person and the data, and the rules of the browser have tests | nginx in front of it |
| The reader of coupons is a service of its own | content from the internet stays away from the data, and only it needs a way out | the ledger opening pages |
| The database of the ledger keeps what each entry was, by triggers | no way of writing an entry can forget it, and every read of the present stays as it was | events as the source of truth |
| An entry without a network waits in the browser, with the key of its request | sending it twice records it once, and the ledger still decides what is accepted | a copy of the data in the browser, to be merged later |
| The site comes built, from its own release | the design system is private, and no pipeline needs its credential | building it again here |
