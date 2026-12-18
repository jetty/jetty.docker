MAKEFLAGS += -j4

# Grouping holds a target's output back until it finishes, so a lone target is
# streamed instead. all and build are aggregates and are grouped like the rest.
ONE_TARGET := $(if $(filter 1,$(words $(MAKECMDGOALS))),$(filter-out all build,$(MAKECMDGOALS)))
ifeq ($(ONE_TARGET),)
MAKEFLAGS += --output-sync=target
endif

VERSIONS = $(foreach df,$(wildcard */*/*/Dockerfile) $(wildcard */*/*/*/Dockerfile),$(df:%/Dockerfile=%))

# update rewrites the files the builds read, so order it first when both are
# asked for. The builds still run in parallel with each other.
ifneq ($(filter update,$(MAKECMDGOALS)),)
$(VERSIONS) library: | update
endif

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

.PHONY: all build update library $(VERSIONS)
