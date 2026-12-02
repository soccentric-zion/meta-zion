# Makefile — standard fleet entry point.
#
# This repository does not use Make to build anything. The build and clean
# targets are deliberate no-ops so automation can run the same commands in
# every repository without special-casing this one.

.PHONY: all build clean help

.DEFAULT_GOAL := help

all: build

build:
	@echo "meta-zion: nothing to build (this repository has no build step)."

clean:
	@echo "meta-zion: nothing to clean (this repository has no build step)."

help:
	@echo "meta-zion — available targets:"
	@echo "  make build   Print a no-op build message"
	@echo "  make clean   Print a no-op clean message"
	@echo "  make help    Show this help"
