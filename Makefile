# The single entry point of the platform: a laptop and CI run the same targets.

SHELL := /bin/bash
.DEFAULT_GOAL := help

# The cabal file is the only place with the version of the platform.
VERSION      := v$(shell sed -n 's/^version: *//p' fintrack.cabal)
DISTRIBUTION := dist/$(VERSION)
SITE         := site/fintrack-site.tar.gz

SOURCES       = $(shell git ls-files --cached --others --exclude-standard '*.hs')
STRICT       := --ghc-options=-Werror
CHART        := chart
BACKUPS      := backups
PORT         ?= 8000
export PORT

# The copy to try things on has a project of its own, so it never meets the real data.
DEMO_PORT    ?= 8010
DEMO         := PORT=$(DEMO_PORT) docker compose --project-name fintrack-demo

OSV_SCANNER := ghcr.io/google/osv-scanner:v2.8.1
GITLEAKS    := ghcr.io/gitleaks/gitleaks:v8.30.1
SHELLCHECK  := koalaman/shellcheck:v0.11.0@sha256:61862eba1fcf09a484ebcc6feea46f1782532571a34ed51fedf90dd25f925a8d

.PHONY: help version run demo demo-stop stop logs status backup smoke image publish install build test binary package \
        lint format format-check docs audit secrets deployment check ci clean

help: ## List the available targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-z-]+:.*## / {printf "  %-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

version: ## Show the version of the platform
	@echo $(VERSION)

# --- Use the platform ---------------------------------------------------------

run: image ## Start FinTrack on http://localhost:8000
	docker compose up --detach --remove-orphans
	@echo "http://localhost:$(PORT)"

demo: image ## Start a copy with made-up data on http://localhost:8010, always from zero
	$(DEMO) down --volumes
	$(DEMO) up --detach
	scripts/demo.sh http://localhost:$(DEMO_PORT)
	@echo "http://localhost:$(DEMO_PORT)"

demo-stop: ## Stop the copy and throw its data away
	$(DEMO) down --volumes

stop: ## Stop FinTrack and keep the data
	docker compose down

logs: ## Follow the logs
	docker compose logs --follow

status: ## Show what is running
	docker compose ps

# Only the owner reads the file, and a broken transfer leaves none behind.
backup: ## Save everything in backups/
	@umask 077; mkdir -p $(BACKUPS); file=$(BACKUPS)/fintrack-$$(date +%Y-%m-%d-%H%M%S).json; \
	  curl --fail --silent --show-error --remove-on-error --output "$$file" http://localhost:$(PORT)/api/backup && echo "$$file"

smoke: ## Ask every running service for something, through the site
	scripts/smoke.sh http://localhost:$(PORT)

image: $(DISTRIBUTION)/fintrack ## Build the image, with the program of this version
	docker build --quiet --build-arg DISTRIBUTION=$(DISTRIBUTION) --tag fintrack:local .

publish: image ## Send the image to a registry: make publish REGISTRY=registry.example.com/fintrack
	@test -n "$(REGISTRY)" || { echo "REGISTRY is required" >&2; exit 1; }
	scripts/publish.sh $(VERSION) "$(REGISTRY)"

$(DISTRIBUTION)/fintrack:
	scripts/fetch.sh $(VERSION) $(DISTRIBUTION)

# --- Build the program --------------------------------------------------------

install: $(SITE) ## Download and build the dependencies
	cabal update
	cabal build all --only-dependencies --enable-tests

build: $(SITE) ## Build everything, failing on any warning
	cabal build all $(STRICT)

test: $(SITE) ## Run the tests
	cabal test all $(STRICT) --test-show-details=direct

binary: $(SITE) ## Build the program that runs on any Linux, in dist/
	scripts/build-binary.sh $(DISTRIBUTION)

package: ## Pack the program that "make binary" built
	scripts/package.sh $(VERSION) $(DISTRIBUTION)

$(SITE): site/version
	scripts/site.sh site/version $(SITE)

# --- Check a change -----------------------------------------------------------

lint: ## Lint the code and the scripts, failing on any suggestion
	hlint $(SOURCES)
	docker run --rm --volume "$(CURDIR):/source:ro" $(SHELLCHECK) $(addprefix /source/,$(wildcard scripts/*.sh compiler/*.sh))

format: ## Format the sources
	fourmolu --mode inplace $(SOURCES)

format-check: ## Fail when a file is not formatted
	fourmolu --mode check $(SOURCES)

docs: $(SITE) ## Build the reference, failing when a public name has no documentation
	cabal haddock lib:fintrack --disable-documentation --haddock-options=--optghc=-Werror 2>&1 | tee /tmp/$(notdir $(CURDIR))-docs.log
	@! grep --extended-regexp 'Missing documentation|^ +[0-9]{1,2}% .* in ' /tmp/$(notdir $(CURDIR))-docs.log

audit: $(SITE) ## Look for known vulnerabilities in the dependencies
	cabal freeze
	docker run --rm --volume "$(CURDIR):/project:ro" $(OSV_SCANNER) \
		scan source --config /project/osv-scanner.toml --lockfile /project/cabal.project.freeze; result=$$?; rm cabal.project.freeze; exit $$result

secrets: ## Look for secrets in the whole history
	docker run --rm --volume "$(CURDIR):/repository:ro" $(GITLEAKS) git --redact --no-banner /repository

deployment: ## Check the compose file and the chart
	docker compose config --quiet
	scripts/check-chart.sh $(VERSION) $(CHART)

check: format-check lint build test deployment ## What a change must pass before a push

ci: check docs audit secrets ## Everything the pipelines enforce

clean: ## Remove the build output
	cabal clean
