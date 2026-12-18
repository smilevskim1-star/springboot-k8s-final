#!/bin/sh
# Minimal Maven wrapper: downloads the Maven version named in
# .mvn/wrapper/maven-wrapper.properties into ~/.m2/wrapper (once) and runs it.
# Works in the Jenkins pod and on Linux/macOS/Git Bash. Needs curl or wget, and tar.
# (If you generated your project at start.spring.io you can use its mvnw instead.)
set -e

BASEDIR=$(cd "$(dirname "$0")" && pwd)
PROPS="$BASEDIR/.mvn/wrapper/maven-wrapper.properties"
URL=$(sed -n 's/^distributionUrl=//p' "$PROPS" | tr -d '\r')
NAME=$(basename "$URL" -bin.tar.gz)
HOME_DIR="${MAVEN_USER_HOME:-$HOME/.m2}/wrapper/dists/$NAME"

if [ ! -x "$HOME_DIR/bin/mvn" ]; then
  echo "mvnw: downloading $URL"
  mkdir -p "$HOME_DIR"
  TMP="$HOME_DIR.tar.gz"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$TMP" "$URL"
  else
    wget -q -O "$TMP" "$URL"
  fi
  tar -xzf "$TMP" -C "$HOME_DIR" --strip-components=1
  rm -f "$TMP"
fi

exec "$HOME_DIR/bin/mvn" "$@"
