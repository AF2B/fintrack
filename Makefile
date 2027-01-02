# The single entry point of the platform: a laptop and CI run the same targets.

SHELL := /bin/bash
.DEFAULT_GOAL := help

# This file is the only place with the version of the platform.
VERSION      := $(shell cat resources/fintrack/platform/version)
DISTRIBUTION := dist/$(VERSION)
SITE         := site/files/fintrack/site/index.edn

# What asks the running services needs nothing but Docker: Babashka comes in a container
# when this machine does not have it.
BABASHKA := babashka/babashka:1.13.225@sha256:0dd6985b8492b3bde9defbd95a7e7daf7d6fcb08102df9de4f07337f99d000a2
ASK      := $(if $(shell command -v bb),bb --config /dev/null --classpath tooling,docker run --rm --network host \
	--volume "$(CURDIR)/tooling:/tooling:ro" $(BABASHKA) bb --classpath /tooling)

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

.PHONY: help version run demo demo-stop stop logs status backup smoke image publish install build test package \
        lint format format-check conventions reflection outdated audit secrets deployment check ci clean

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
	$(ASK) -x fintrack.tooling.demo/fill :site http://localhost:$(DEMO_PORT)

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
	$(ASK) -x fintrack.tooling.smoke/run :site http://localhost:$(PORT)

image: $(DISTRIBUTION)/fintrack.jar ## Build the image, with the program of this version
	docker build --quiet --build-arg DISTRIBUTION=$(DISTRIBUTION) --tag fintrack:local .

publish: image ## Send the image to a registry: make publish REGISTRY=registry.example.com/fintrack
	@test -n "$(REGISTRY)" || { echo "REGISTRY is required" >&2; exit 1; }
	scripts/publish.sh $(VERSION) "$(REGISTRY)"

$(DISTRIBUTION)/fintrack.jar:
	scripts/fetch.sh $(VERSION) $(DISTRIBUTION)

# --- Build the program --------------------------------------------------------

install: $(SITE) ## Download the site, the dependencies and the tools
	clojure -P
	clojure -P -T:build
	for alias in test lint fmt; do clojure -P -M:$$alias || exit 1; done
	bb -e nil

build: $(SITE) ## Build the program of this version, in dist/
	bb -x fintrack.tooling.program/build :folder $(DISTRIBUTION) :version $(VERSION)

test: $(SITE) ## Run the tests
	clojure -M:test

package: ## Pack the program that "make build" built
	scripts/package.sh $(VERSION) $(DISTRIBUTION)

$(SITE): site/version
	bb -x fintrack.tooling.site/fetch

# --- Check a change -----------------------------------------------------------

lint: ## Lint the code and the scripts, failing on any warning
	clojure -M:lint
	docker run --rm --volume "$(CURDIR):/source:ro" $(SHELLCHECK) $(addprefix /source/,$(wildcard scripts/*.sh))

format: ## Format the sources
	clojure -M:fmt fix

format-check: ## Fail when a file is not formatted
	clojure -M:fmt check

conventions: ## Check the documentation of the public names and the layout
	bb -x borba.tooling.conventions/check

reflection: $(SITE) ## Fail when a call needs reflection
	bb -x borba.tooling.reflection/check

outdated: ## List the dependencies that have a newer version
	clojure -M:outdated

audit: ## Look for known vulnerabilities in the dependencies
	bb -x borba.tooling.sbom/generate
	docker run --rm --volume "$(CURDIR):/project:ro" $(OSV_SCANNER) \
		scan source --config /project/osv-scanner.toml --lockfile /project/target/sbom.cdx.json

secrets: ## Look for secrets in the whole history
	docker run --rm --volume "$(CURDIR):/repository:ro" $(GITLEAKS) git --redact --no-banner /repository

deployment: ## Check the compose file and the chart
	docker compose config --quiet
	scripts/check-chart.sh $(VERSION) $(CHART)

check: format-check lint conventions reflection test deployment ## What a change must pass before a push

ci: check audit secrets ## Everything the pipelines enforce

clean: ## Remove the build output
	rm -rf target .cpcache site/files
