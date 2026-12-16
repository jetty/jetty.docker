MAKEFLAGS += -j4

# Grouping holds a target's output back until it finishes, so a lone target is
# streamed instead. all and build are aggregates and are grouped like the rest.
ONE_TARGET := $(if $(filter 1,$(words $(MAKECMDGOALS))),$(filter-out all build,$(MAKECMDGOALS)))
ifeq ($(ONE_TARGET),)
MAKEFLAGS += --output-sync=target
endif

VERSIONS = $(foreach df,$(wildcard */*/*/Dockerfile) $(wildcard */*/*/*/Dockerfile),$(df:%/Dockerfile=%))

all: build

build: $(VERSIONS)

define jetty-version
$1:
	docker build --pull --network host --no-cache \
		--build-arg BUILDKIT_DOCKERFILE_CHECK=skip=LegacyKeyValueFormat \
		-t jetty:$(shell echo $1 | sed -e 's/\(.*\)\/\([^/]\+\)\/\([^/]\+\)/\2-\3-\1/g' | sed -e 's/\//-/g') $1
endef
$(foreach version,$(VERSIONS),$(eval $(call jetty-version,$(version))))

update:
	docker run --rm --user $$(id -u):$$(id -g) -v $$(pwd):/work -w /work buildpack-deps ./update.sh

library:
	@docker run --rm --user $$(id -u):$$(id -g) -v $$(pwd):/work -w /work buildpack-deps ./generate-stackbrew-library.sh

add-version:
	@test -n "$(VERSION)" -a -n "$(FROM)" || { echo >&2 "usage: make add-version FROM=12.1 VERSION=12.2"; exit 1; }
	@test -n "$(strip $(wildcard */$(FROM)) $(wildcard */*/$(FROM)))" || { echo >&2 "no directories for $(FROM)"; exit 1; }
	@set -e; for d in $(wildcard */$(FROM)) $(wildcard */*/$(FROM)); do \
		dest="$${d%/$(FROM)}/$(VERSION)"; \
		test ! -e "$$dest" || { echo >&2 "$$dest already exists"; exit 1; }; \
		cp -a "$$d" "$$dest"; \
		echo "created $$dest"; \
	done
	$(MAKE) update
	@echo
	@echo "Now decide whether $(VERSION) owns the unversioned tags:"
	@echo "  generate-stackbrew-library.sh -> defaultVersions"

remove-version:
	@test -n "$(VERSION)" || { echo >&2 "usage: make remove-version VERSION=12.0"; exit 1; }
	@test -n "$(strip $(wildcard */$(VERSION)) $(wildcard */*/$(VERSION)))" || { echo >&2 "no directories for $(VERSION)"; exit 1; }
	git rm -r -q -- $(wildcard */$(VERSION)) $(wildcard */*/$(VERSION))
	@grep -q 'defaultVersions=.*"$(VERSION)' generate-stackbrew-library.sh && echo >&2 "warning: defaultVersions still names $(VERSION); the unversioned tags would disappear from the library file" || true

.PHONY: all build update library add-version remove-version $(VERSIONS)
