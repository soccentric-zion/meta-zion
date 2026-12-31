# Makefile — standard fleet entry point.
#
# This repository does not use Make to build anything. The build and clean
# targets are deliberate no-ops so automation can run the same commands in
# every repository without special-casing this one. `make test` checks the
# shell scripts of the layer.

.PHONY: all build test test-disk clean help

.DEFAULT_GOAL := help

all: build

build:
	@echo "meta-zion: nothing to build (this repository has no build step)."

test:
	@sh tests/run.sh

test-disk:
	@sh tests/disk/run.sh

clean:
	@echo "meta-zion: nothing to clean (this repository has no build step)."

help:
	@echo "meta-zion — available targets:"
	@echo "  make build   Print a no-op build message"
	@echo "  make test    Check the scripts of the layer (updates need Docker, privileged)"
	@echo "  make test-disk  Test the disk and update scripts (Docker, privileged)"
	@echo "  make clean   Print a no-op clean message"
	@echo "  make help    Show this help"

# Standard fleet targets: every repository exposes setup/build/test/lint.

.PHONY: setup
setup:
	@echo "meta-zion: not applicable: this repository has no setup step."

.PHONY: lint
lint:
	@echo "meta-zion: not applicable: this repository has no lint step."

# Standard fleet target: run the same stages as .basecamp.yml locally.
.PHONY: ci
ci: ## Run the Basecamp pipeline stages locally (setup, build, test, lint)
	@./bootstrap.sh
