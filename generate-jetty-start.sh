#!/bin/sh

if [ -z "$JETTY_START" ] ; then
	JETTY_START=$JETTY_BASE/jetty.start
fi
rm -f "$JETTY_START"

DRY_RUN=$(/docker-entrypoint.sh "$@" --dry-run | tee /dev/stderr)
DRY_RUN=$(echo "$DRY_RUN" \
	| grep -E '[^ ]*java .*org\.eclipse\.jetty\.xml\.XmlConfiguration ' \
	| sed -e 's/ -Djava.io.tmpdir=[^ ]*//g' -e 's/\\$//')

# The filter yields nothing unless the dry run printed a command to exec.
if [ -z "$DRY_RUN" ]; then
	echo "jetty dry run failed:"
	exit 1
fi

echo "# JETTY_VERSION: $JETTY_VERSION" > "$JETTY_START"
echo "exec $DRY_RUN" >> "$JETTY_START"

if ! [ -s "$JETTY_START" ]; then
	echo "jetty start file could not be written: $JETTY_START"
	exit 1
fi
