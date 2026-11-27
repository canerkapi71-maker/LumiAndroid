#!/usr/bin/env sh
set -eu
VERSION=8.9
BASE="${HOME}/.gradle/lumi-wrapper"
GRADLE_HOME="${BASE}/gradle-${VERSION}"
if [ ! -x "${GRADLE_HOME}/bin/gradle" ]; then
  mkdir -p "${BASE}"
  ZIP="${TMPDIR:-/tmp}/gradle-${VERSION}-bin.zip"
  echo "Gradle ${VERSION} indiriliyor..."
  curl -fL "https://services.gradle.org/distributions/gradle-${VERSION}-bin.zip" -o "${ZIP}"
  unzip -oq "${ZIP}" -d "${BASE}"
fi
exec "${GRADLE_HOME}/bin/gradle" "$@"
