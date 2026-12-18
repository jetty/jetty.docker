#!/bin/sh

if [ -z "$JETTY_START" ] ; then
	JETTY_START=$JETTY_BASE/jetty.start
fi
rm -f "$JETTY_START"

DRY_RUN=$(/docker-entrypoint.sh "$@" --dry-run)
STATUS=$?
echo "$DRY_RUN" >&2

if [ $STATUS -ne 0 ]; then
	echo "jetty dry run failed with exit status $STATUS" >&2
	exit 1
fi

COMMAND=$(echo "$DRY_RUN" \
	| grep -E "^('[^']*java'|[^ ]*java) " \
	| sed -e 's/ -Djava.io.tmpdir=[^ ]*//g' -e 's/\\$//')

if [ -z "$COMMAND" ]; then
	echo "jetty dry run printed no command to exec" >&2
	exit 1
fi

echo "# JETTY_VERSION: $JETTY_VERSION" > "$JETTY_START"
echo "exec $COMMAND" >> "$JETTY_START"

if ! [ -s "$JETTY_START" ]; then
	echo "jetty start file could not be written: $JETTY_START" >&2
	exit 1
fi
