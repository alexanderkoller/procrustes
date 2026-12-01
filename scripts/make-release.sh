#! /bin/bash

# Bundles the procrustes package up for release. Run it from the procrustes/
# directory.
#
# Usage: ./scripts/make-release.sh <VERSION>
#
# The resulting release package will be in release/preview/<PACKAGE>/<VERSION>.

PACKAGE=procrustes
VERSION=$1

if [ -z "$VERSION" ];
then
    echo "You need to specify a version number."
    exit 1
fi

RELEASE_DIR=release/preview/$PACKAGE/$VERSION

# Put together release
rm -rf $RELEASE_DIR
mkdir -p $RELEASE_DIR

cp lib.typ $RELEASE_DIR/
cp -r src $RELEASE_DIR/
cp README.md $RELEASE_DIR/
# (The documentation that the README links to; typst.toml excludes it from
# the bundle that the compiler downloads.)
cp -r docs $RELEASE_DIR/
cp LICENSE $RELEASE_DIR/

# replace version in typst.toml
sed -e "s/VERSION/$VERSION/g" -e "s/^version = .*/version = \"$VERSION\"/" typst-package.toml > $RELEASE_DIR/typst.toml

echo "Package is ready for release in $RELEASE_DIR."
