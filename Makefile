# Day-2 commands; run `make` in the repo root to list them.

# Flakes even where Nix doesn't enable them yet (before the first switch).
NIX = nix --extra-experimental-features 'nix-command flakes'

.DEFAULT_GOAL := help
.NOTPARALLEL:
.PHONY: help switch update upgrade check fmt gc

help: ## List the targets
	@awk 'BEGIN { FS = ":.*## " } /^[a-z]+:.*## / { printf "  make %-10s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

switch: ## Apply the configuration (also the first time)
	$(NIX) run .#$(USER)

update: ## Update flake.lock
	$(NIX) flake update

upgrade: update switch ## update, then switch

check: ## Build this system's checks, evaluate every system's
	$(NIX) flake check
	$(NIX) flake check --all-systems --no-build # evaluates the systems omitted above

fmt: ## Format all Nix files
	$(NIX) fmt

gc: ## Delete generations older than 30 days (keeps the one in use then), collect garbage
	nix-collect-garbage --delete-older-than 30d
