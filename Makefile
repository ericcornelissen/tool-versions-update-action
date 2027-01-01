# SPDX-License-Identifier: MIT-0

ifneq (, $(shell which docker))
	CONTAINER_ENGINE?=docker
else
	CONTAINER_ENGINE?=podman
endif

SHELL_SCRIPTS:=./bin/*.sh ./lib/*.sh
SPEC_SCRIPTS:=./spec/*.sh ./spec/**/*.sh

COVERAGE_DIR:=./_coverage
REPORT_DIR:=./_reports
TMP_DIR:=./.tmp

ASDF:=$(TMP_DIR)/.asdf
DEV_IMG:=$(TMP_DIR)/.dev-img

DEV_ENV_NAME:=tool-versions-update-action-dev
DEV_IMG_NAME:=$(DEV_ENV_NAME)-img

SHELLCHECK_OPTS:='--enable=add-default-case --enable=avoid-negated-conditions --enable=avoid-nullary-conditions --enable=check-set-e-suppressed --enable=deprecate-which --enable=quote-safe-variables --enable=require-double-brackets --enable=require-double-equals --enable=require-variable-braces --enable=useless-use-of-cat'

################################################################################
### Commands ###################################################################
################################################################################

.PHONY: default
default: help

.PHONY: clean
clean: ## Clean the repository
	@git clean -fx \
		$(COVERAGE_DIR) \
		$(REPORT_DIR) \
		$(TMP_DIR)

.PHONY: coverage
coverage: $(ASDF) | $(TMP_DIR) ## Run tests with coverage
	@shellspec --kcov

.PHONY: dev-env dev-img
dev-env: dev-img ## Run an ephemeral development environment container
	@$(CONTAINER_ENGINE) run \
		-it \
		--rm \
		--workdir "/tool-versions-update-action" \
		--mount "type=bind,source=$(shell pwd),target=/tool-versions-update-action" \
		--name "$(DEV_ENV_NAME)" \
		"$(DEV_IMG_NAME)"

dev-img: $(DEV_IMG) ## Build a development environment container image

.PHONY: format
format: $(ASDF) ## Format the source code
	@shfmt --simplify --write $(SHELL_SCRIPTS)

.PHONY: help
help: ## Show this help message
	@printf "Usage: make <command>\n\n"
	@printf "Commands:\n"
	@awk -F ':(.*)## ' '/^[a-zA-Z0-9%\\\/_.-]+:(.*)##/ { \
		printf "  \033[36m%-30s\033[0m %s\n", $$1, $$NF \
	}' $(MAKEFILE_LIST)

.PHONY: check check-ci check-container check-formatting check-sh check-yml
check: check-ci check-container check-formatting check-sh check-yml ## Run check-*

check-ci: $(ASDF) ## Check CI workflow files
	@SHELLCHECK_OPTS=$(SHELLCHECK_OPTS) \
		actionlint \
		-config-file .actionlint.yml

check-container: $(ASDF) ## Check the Containerfile
	@hadolint Containerfile.dev

check-formatting: $(ASDF) ## Check the source code formatting
	@shfmt --diff $(SHELL_SCRIPTS)

check-sh: $(ASDF) ## Check shell scripts
	@SHELLCHECK_OPTS=$(SHELLCHECK_OPTS) \
		shellcheck \
		$(SHELL_SCRIPTS) $(SPEC_SCRIPTS)

check-yml: $(ASDF) ## Check YAML files
	@yamllint -c .yamllint.yml .

.PHONY: sast
sast: sast-ades sast-zizmor ## Perform static application security testing

sast-ades: # v26.03.0
	@$(CONTAINER_ENGINE) run \
		--rm \
		--volume $(shell pwd):/src \
		docker.io/ericornelissen/ades@sha256:7e13eaba002d2c3870145c2247e42c42f8332b550e9dfac29d91930a677e01e3 \
		./commit/action.yml \
		./pr/action.yml \
		./action.yml

sast-zizmor: # v1.33.1
	@$(CONTAINER_ENGINE) run \
		--rm \
		--volume $(shell pwd):/src \
		ghcr.io/zizmorcore/zizmor@sha256:ecd3ffe6158de1322e05a044ed43749bee12b1dccb7e1a7859bc6ac4b2a1c516 \
		--config /src/.zizmor.yml \
		--pedantic \
		/src/commit/action.yml \
		/src/pr/action.yml \
		/src/action.yml

.PHONY: test test-e2e
test: $(ASDF) | $(TMP_DIR) ## Run tests
	@shellspec

.PHONY: update-actions
update-actions: ## Update (and pin) all actions used by these actions
	@$(CONTAINER_ENGINE) run \
		--rm \
		--workdir "/tool-versions-update-action" \
		--mount "type=bind,source=$(shell pwd),target=/tool-versions-update-action" \
		--name "tool-versions-update-action-update-actions" \
		--entrypoint "npx" \
		--env "GH_ADMIN_TOKEN" \
		"docker.io/node:current-alpine" \
		\
		"--update-notifier=false" \
		"--yes" \
		"pin-github-action@^2.0.2" \
		"commit/action.yml" "pr/action.yml" "action.yml"

.PHONY: verify
verify: check test ## Verify project is in a good state

################################################################################
### Targets ####################################################################
################################################################################

$(TMP_DIR):
	@mkdir $(TMP_DIR)

$(ASDF): .tool-versions | $(TMP_DIR)
	@asdf install || true
	@touch $(ASDF)

$(DEV_IMG): .tool-versions Containerfile.dev | $(TMP_DIR)
	@$(CONTAINER_ENGINE) build --file Containerfile.dev --tag $(DEV_IMG_NAME) .
	@touch $(DEV_IMG)
