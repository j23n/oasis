# Oasis: every command a contributor, an agent and CI run (j23n/apple-ci, README.md).

SHELL := /bin/bash

PROJECT_SPEC := project.yml
XCODEPROJ := Oasis.xcodeproj
SCHEME := Oasis
PLATFORMS := ios
SWIFT_PACKAGES := Packages/OasisCore
# The project lists every file, so it's written again when a folder gains or loses one.
PROJECT_INPUTS := $(shell find App -type d)
# These tap through the app in the simulator. Its logic is tested in the package.
TEST_APP_PLATFORMS := ios

include .apple-ci/apple.mk

.PHONY: help bootstrap test ci-linux ci-macos screenshots watch-screenshots clean

help:
	@echo "make bootstrap   what a Mac needs, and the Xcode project"
	@echo "make test        the core's tests (Mac and Linux)"
	@echo "make build       the app, unsigned"
	@echo "make test-app    taps through the app in the simulator"
	@echo "make screenshots a picture of every screen, with made-up data"
	@echo "make watch-screenshots   the same for the watch"
	@echo "make ci-linux | ci-macos   what CI runs, by hand only"

bootstrap: tools project

test: swift-test

ci-linux: test

ci-macos: test build test-app

# Into screenshots/. SCREENS="midday bible" takes only these.
screenshots:
	Scripts/screenshots.sh screenshots $(SCREENS)

watch-screenshots:
	Scripts/watch-screenshots.sh screenshots/watch $(SCREENS)

clean:
	rm -rf $(XCODEPROJ) .build screenshots
