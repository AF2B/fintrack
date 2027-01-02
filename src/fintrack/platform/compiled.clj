(ns fintrack.platform.compiled
  "Names every namespace that a configuration loads, so that the build compiles
   them into the program: it starts in less time. Nothing loads this one while
   the program runs."
  (:require
   [borba.handlers.component]
   [borba.interceptors.component]
   [borba.routes.component]
   [borba.server.component]
   [fintrack.coupons.api]
   [fintrack.coupons.central-bank]
   [fintrack.coupons.government]
   [fintrack.coupons.tax-office]
   [fintrack.gateway.door]
   [fintrack.gateway.forward]
   [fintrack.gateway.own]
   [fintrack.goals.api.backup]
   [fintrack.goals.api.budgets]
   [fintrack.goals.api.goals]
   [fintrack.goals.ledger]
   [fintrack.ledger.api.accounts]
   [fintrack.ledger.api.attachments]
   [fintrack.ledger.api.backup]
   [fintrack.ledger.api.categories]
   [fintrack.ledger.api.entries]
   [fintrack.ledger.api.files]
   [fintrack.ledger.api.forecasts]
   [fintrack.ledger.api.journal]
   [fintrack.ledger.api.plans]
   [fintrack.platform.site]
   [fintrack.reporting.api]
   [fintrack.reporting.source]
   [fintrack.reporting.typst]
   [fintrack.service.component]))
