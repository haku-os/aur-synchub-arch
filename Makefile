.DEFAULT_GOAL := help

.PHONY: help build install test srcinfo clean

help:
	@awk 'BEGIN {FS = ":.*## "} /^[a-z0-9-]+:.*## / {printf "  %-12s %s\n", $$1, $$2}' $(firstword $(MAKEFILE_LIST))

build: ## Build package with makepkg
	makepkg -s --noconfirm

install: ## Build and install locally (makepkg -si)
	makepkg -si --noconfirm

test: ## Run package verification tests
	bash tests/test-package-install.sh

srcinfo: ## Regenerate .SRCINFO from PKGBUILD
	makepkg --printsrcinfo > .SRCINFO

clean: ## Clean build artifacts
	rm -rf src pkg *.tar.gz *.pkg.tar.zst
