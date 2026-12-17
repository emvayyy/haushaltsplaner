#!/bin/sh
# Vor jedem Commit ausführen: setzt eine neue Version in index.html und version.txt,
# damit installierte Apps (iOS Home-Bildschirm) sich automatisch aktualisieren.
v=$(date -u +%Y%m%d%H%M%S)
sed -i "s/^const APP_VERSION = \"[^\"]*\";/const APP_VERSION = \"$v\";/" index.html
printf '%s\n' "$v" > version.txt
echo "Version $v"
