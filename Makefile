# The single entry point of the platform.

SHELL := /bin/bash
.DEFAULT_GOAL := help

SERVICES := services
SHELLCHECK := koalaman/shellcheck:v0.11.0@sha256:61862eba1fcf09a484ebcc6feea46f1782532571a34ed51fedf90dd25f925a8d
BACKUPS := backups
CHART := chart
PORT ?= 8000
export PORT

.PHONY: help install run stop logs status backup test publish check

help: ## List the available targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-z-]+:.*## / {printf "  %-10s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

install: ## Bring every service and build its image
	scripts/fetch.sh versions $(SERVICES)
	$(MAKE) -C $(SERVICES)/fintrack-web install image
	docker compose build

run: ## Start FinTrack on http://localhost:8000
	docker compose up --detach
	@echo "http://localhost:$(PORT)"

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

test: ## Ask every running service for something, through the site
	scripts/smoke.sh http://localhost:$(PORT)

publish: ## Send the images to a registry: make publish REGISTRY=registry.example.com/fintrack
	@test -n "$(REGISTRY)" || { echo "REGISTRY is required" >&2; exit 1; }
	scripts/publish.sh versions "$(REGISTRY)"

check: ## Check the files of this repository
	docker compose config --quiet
	scripts/check-chart.sh versions $(CHART)
	docker run --rm --volume "$(CURDIR)/scripts:/scripts:ro" $(SHELLCHECK) $(addprefix /,$(wildcard scripts/*.sh))
