#!/bin/bash

paths=( "$@" )
if [ ${#paths[@]} -eq 0 ]; then
	paths=( $(find -mindepth 4 -maxdepth 5 -name "Dockerfile" | sed -e 's/\.\///' | sed -e 's/\/Dockerfile//' | sort -nr) )
fi
paths=( "${paths[@]%/}" )

declare -A versionToPaths
for path in "${paths[@]}"; do
	version=$(grep -e "ENV JETTY_VERSION" "$path"/Dockerfile | sed "s|.*ENV JETTY_VERSION \(.*\)|\1|")
	versionToPaths["$version"]+=" $path"
done

for version in "${!versionToPaths[@]}"; do
	echo "Version: $version"
	read -r -a versionPaths <<< "${versionToPaths[$version]}"
	for path in "${versionPaths[@]}"; do
		echo "    - $path"
	done
done
