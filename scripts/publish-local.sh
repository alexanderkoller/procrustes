#! /bin/bash

# Installs the procrustes releases in the release directory on this machine.
# Run it from the procrustes/ directory, after make-release.sh.
#
# tracl and tracoli import "@preview/procrustes:<version>". Typst looks for
# @preview packages in the local data directory before downloading them, so
# the release is copied into packages/preview as well as packages/local. This
# lets the templates use an unpublished procrustes version; remove
# packages/preview/procrustes/<version> again once that version is on Typst
# Universe.
#
# Usage: ./scripts/publish-local.sh

PACKAGE=procrustes
case "$(uname)" in
    Darwin) DATA="$HOME/Library/Application Support/typst/packages" ;;
    *) DATA="${XDG_DATA_HOME:-$HOME/.local/share}/typst/packages" ;;
esac

for NAMESPACE in local preview; do
    mkdir -p "$DATA/$NAMESPACE"
    cp -r release/preview/$PACKAGE "$DATA/$NAMESPACE"
done
echo "Installed $PACKAGE into $DATA/local and $DATA/preview."
