# pocknix-os: Arch-ARM dual-session distro for Qualcomm handhelds (DEVICE=<soc> picks the SoC family)
# See "Building" in CONTRIBUTING.md for the build quick start.
#
# Most targets build an aarch64 Linux image and must run on a Linux host as root
# (chroot/mount). Override config in config/pocknix.conf or via the environment.

SHELL   := /bin/bash
SCRIPTS := scripts
# rm -rf follows a bind mount a killed build left in a chroot (localrepo, ccache) into the real dir.
CHROOTS_UNMOUNTED := ! findmnt -rno TARGET 2>/dev/null | grep -q "^$(CURDIR)/build/pkgbuild-root" \
  || { echo "a package chroot under build/ is still mounted: unmount it first"; exit 1; }

.DEFAULT_GOAL := help

.PHONY: help sync bootstrap build kernel packages sd-image android-image snapshot base-diff extend-base stage stage-check publish stage-shared stage-check-shared publish-shared publish-image install check du trim clean distclean

help: ## Show this help
	@echo "pocknix-os build targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
	  | awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

sync: ## Vendor the ROCKNIX kernel + device integration for the selected DEVICE's SoC
	@$(SCRIPTS)/sync.sh

bootstrap: ## Download + verify + extract the ALARM base rootfs (root, Linux)
	@$(SCRIPTS)/bootstrap.sh

build: ## Image build: bootstrap -> packages -> assemble; needs 'make kernel' first (root, Linux)
	@$(SCRIPTS)/build-image.sh

kernel: ## Build only the in-project kernel (linux-pocknix-<soc>)
	@$(SCRIPTS)/build-kernel.sh

packages: ## Build local pocknix-* packages -> build/localrepo/{<soc>,shared} (root); skips up-to-date ones. PKG="a b" forces a subset
	@$(SCRIPTS)/build-packages.sh $(PKG)

sd-image: ## Build a flashable SD boot-test image (needs build + kernel) (root, Linux)
	@$(SCRIPTS)/build-sd-image.sh

android-image: ## Build stock-ABL Android boot images + btrfs root image for android-style boards (root, Linux)
	@$(SCRIPTS)/build-android-image.sh

snapshot: ## Freeze the ALARM base a fresh build used -> [pocknix-base] on R2 + lockfile + pins (user, no sudo)
	@$(SCRIPTS)/snapshot-base.sh

base-diff: ## Vet a snapshot dry run: watchlist moves + open upstream issues, fresh upstream bumps (auto after a dry run)
	@$(SCRIPTS)/base-diff.sh

extend-base: ## Host extra ALARM packages in the LIVE base without a re-cut (PKG="samba ..."; deps must already be in it; user, no sudo)
	@$(SCRIPTS)/extend-base.sh $(PKG)

stage: ## Mirror the LIVE repo into build/stage + swap in PKG="a b" (publish source; user, no sudo). DROP="x" removes a live package
	@POCKNIX_STAGE_DROP="$(DROP)" $(SCRIPTS)/stage-repo.sh $(PKG)

stage-check: ## Re-run the consistency gate on the staged repo (runs automatically at the end of 'make stage')
	@$(SCRIPTS)/stage-check.sh

publish: ## Sign + publish the staged repo (run 'make stage' first; user, no sudo)
	@$(SCRIPTS)/publish-repo.sh $(PUBLISH_ARGS)

stage-shared: ## Stage the SoC-neutral [pocknix-shared] repo (PKG="a b" [DROP="x"]; once, not per SoC)
	@POCKNIX_REPO_SCOPE=shared POCKNIX_STAGE_DROP="$(DROP)" $(SCRIPTS)/stage-repo.sh $(PKG)

stage-check-shared: ## Re-run the consistency gate on the staged [pocknix-shared] repo
	@POCKNIX_REPO_SCOPE=shared $(SCRIPTS)/stage-check.sh

publish-shared: ## Sign + publish the staged [pocknix-shared] repo (run 'make stage-shared' first)
	@POCKNIX_REPO_SCOPE=shared $(SCRIPTS)/publish-repo.sh $(PUBLISH_ARGS)

publish-image: ## Compress + checksum + upload the SD image for download
	@$(SCRIPTS)/publish-image.sh

install: ## Point at the on-device internal installer (pocknix-install-internal); nothing runs on the host
	@$(SCRIPTS)/install.sh

check: ## Preflight: validate harness + any built artifacts
	@$(SCRIPTS)/check.sh

du: ## Show build/ disk usage breakdown (find the space hogs)
	@du -sh build/* 2>/dev/null | sort -h; \
	 [ -d build/kernel ] && { echo '--- build/kernel ---'; du -sh build/kernel/* 2>/dev/null | sort -h; } || true

trim: ## Reclaim space: drop the regenerable kernel SOURCE trees (keeps out/, rootfs, image)
	@sudo rm -rf build/kernel/*/linux-*
	@echo "trimmed kernel source tree (regenerated on next 'make kernel'); kept out/, rootfs, image, cache"

clean: ## Remove build output: rootfs, image, kernel, package chroots (keeps download + compiler caches)
	@$(CHROOTS_UNMOUNTED)
	@sudo rm -rf build/rootfs build/image build/localrepo build/kernel build/pkgbuild-root*
	@echo "cleaned build artifacts (download + compiler caches kept)"

distclean: ## Remove all build output including caches
	@$(CHROOTS_UNMOUNTED)
	@sudo rm -rf build/rootfs build/image build/localrepo build/kernel build/pkgbuild-root* build/cache build/ccache
	@echo "removed all build output"
