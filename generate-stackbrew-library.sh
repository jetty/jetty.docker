#!/bin/bash
set -ueo pipefail
shopt -s globstar

defaultJdk="jdk25"
# One entry per major line, naming the series that owns its bare tags. Append, never replace.
defaultVersions=("12.1")
defaultImage="eclipse-temurin"
excludedBases=("azul")

isDefaultVersion() {
	for v in "${defaultVersions[@]}"; do
		if [[ "$1" =~ ^"$v"(\.|$) ]]; then
			return 0
		fi
	done

	return 1
}

cd "$(dirname "$(readlink -f "$BASH_SOURCE")")"
paths=( $(find -mindepth 4 -maxdepth 5 -name "Dockerfile" | sed -e 's/\.\///' | sed -e 's/\/Dockerfile//' | sort -nr) )
url='https://github.com/jetty/jetty.docker.git'

cat <<-EOH
	Maintainers: Lachlan Roberts <lachlan@webtide.com> (@lachlan-roberts),
	             Olivier Lamy <olamy@webtide.com> (@olamy),
	             Joakim Erdfelt <joakim@webtide.com> (@joakime)
	GitRepo: $url
EOH

declare -a tags
declare -A tagsSeen=()
addTag() {
	local tag="$1"

	if [ ${#tagsSeen[$tag]} -gt 0 ]; then
		return
	fi

	tags+=("$tag")
	tagsSeen[$tag]=1
}

for path in "${paths[@]}"; do

	# Skip if this image has been excluded.
	for excluded in "${excludedBases[@]}"; do
		if [[ "$path" =~ ^$excluded.* ]]; then
        continue 2
    fi
	done

	tags=()

	directory="$path"
	commit="$(git log -1 --format='format:%H' -- "$directory")"
	if [ -z "$commit" ]; then
		echo "$directory has no commit; commit it before generating the library file." >&2
		exit 1
	fi
	fullVersion="$(grep -m1 'ENV JETTY_VERSION ' "$directory/Dockerfile" | cut -d' ' -f3)"

	imageTag="${path##*/}"
	remainingPath="${path%/*}"
	baseImage="${remainingPath%/*}"

	# We can't add a / in a tag so we must replace it.
	baseImage="$(echo $baseImage | sed -r 's/\//-/g')"

	# If the parent image is AL2023 based, also emit -al2023- tag variants so
	# that users can pin to that distribution explicitly.
	al2023Suffix=""
	if grep -qE '^FROM .*-al2023([[:space:]]|$)' "$directory/Dockerfile"; then
		al2023Suffix="al2023-"
	fi

	# Collect the potential fullVersion aliases
	declare -a versionAliases
	versionAliases=()
	if [[ "$fullVersion" != *.v* ]]; then
		# From Jetty 10 we no longer use the *.v* fullVersion format.
		versionAliases+=("$fullVersion")
	fi

	partialVersion="$fullVersion"
	while [[ "$partialVersion" == *.* ]]; do
		partialVersion="${partialVersion%.*}"
		versionAliases+=("$partialVersion")
	done

	# If this is the default base image we don't need to include the base image name in the tag.
	if [ "$baseImage" = "$defaultImage" ]; then
		# Output ${versionAliases[@]} without JDK.
		# e.g. 9.2.10, 9.2
		if [ "$imageTag" = "$defaultJdk" ]; then
			for va in "${versionAliases[@]}"; do
				if [[ "$va" == *.* ]] || isDefaultVersion "$fullVersion"; then
					addTag "$va"
				fi
			done
		fi

		# Output ${versionAliases[@]} with JDK suffixes.
		# e.g. 9.2.10-jre7, 9.2-jre7, 9-jre7, 9-jre11-slim
		for va in "${versionAliases[@]}"; do
			if [[ "$va" == *.* ]] || isDefaultVersion "$fullVersion"; then
				addTag "$va-$imageTag"
			fi
		done
	fi

	# Output ${versionAliases[@]} without JDK, with the base image name.
	# e.g. 9.2.10-openjdk, 9.2-openjdk
	if [ "$imageTag" = "$defaultJdk" ]; then
		for va in "${versionAliases[@]}"; do
			if [[ "$va" == *.* ]] || isDefaultVersion "$fullVersion"; then
				addTag "$va-$baseImage"
				if [ -n "$al2023Suffix" ]; then
					addTag "$va-$al2023Suffix$baseImage"
				fi
			fi
		done
	fi

	# Output ${versionAliases[@]} with JDK suffixes and baseImage.
	# e.g. 9.2.10-jre7-openjdk, 9.2-jre7-openjdk, 9-jre7-openjdk, 9-jre11-slim-openjdk
	for va in "${versionAliases[@]}"; do
		if [[ "$va" == *.* ]] || isDefaultVersion "$fullVersion"; then
			addTag "$va-$imageTag-$baseImage"
			if [ -n "$al2023Suffix" ]; then
				addTag "$va-$imageTag-$al2023Suffix$baseImage"
			fi
		fi
	done

	# The default image at the default version owns the unversioned tags.
	# e.g. latest, jdk25, jdk21
	if [ "$baseImage" = "$defaultImage" ] && isDefaultVersion "$fullVersion" && [[ "$imageTag" != *alpine* ]]; then
		if [ "$imageTag" = "$defaultJdk" ]; then
			addTag "latest"
		fi
		addTag "$imageTag"
	fi

	if [ ${#tags[@]} -eq 0 ]; then
		echo "$directory produced no tags; another directory claimed them all." >&2
		exit 1
	fi

	echo
	echo "Tags:$(IFS=, ; echo "${tags[*]/#/ }")"
	if [ -f "$directory/arches" ]; then
		echo "Architectures: $(< "$directory/arches")"
	else
		echo "Architectures: amd64, arm64v8"
	fi
	echo "Directory: $directory"
	echo "GitCommit: $commit"
done

if [ -z "${tagsSeen[latest]:-}" ]; then
	echo "no directory matched defaultImage/defaultVersions/defaultJdk; latest and the bare version tags would be missing." >&2
	exit 1
fi
