#!/bin/bash
set -euo pipefail

# Build a .deb package for LegionIO.
# Supports two backends:
#   1. fpm (recommended, works on any platform): gem install fpm
#   2. dpkg-buildpackage (Debian/Ubuntu native)
#
# Usage:
#   bash scripts/build-deb.sh [--fpm|--native] [--version VERSION]
#
# Environment variables:
#   BUILD_BACKEND   fpm | native  (default: auto-detect)
#   PACKAGE_VERSION              (default: 1.4.107)
#   PACKAGE_RELEASE              (default: 1)
#   OUTPUT_DIR                   (default: ./dist)

PACKAGE_NAME="legionio"
PACKAGE_VERSION="${PACKAGE_VERSION:-1.4.107}"
PACKAGE_RELEASE="${PACKAGE_RELEASE:-1}"
PACKAGE_ARCH="all"
OUTPUT_DIR="${OUTPUT_DIR:-$(dirname "$0")/../dist}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PACKAGES_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

# Parse CLI flags
BUILD_BACKEND="${BUILD_BACKEND:-auto}"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --fpm)     BUILD_BACKEND="fpm";    shift ;;
    --native)  BUILD_BACKEND="native"; shift ;;
    --version) PACKAGE_VERSION="$2";  shift 2 ;;
    *)
      echo "Unknown argument: $1" >&2
      echo "Usage: $0 [--fpm|--native] [--version VERSION]" >&2
      exit 1
      ;;
  esac
done

# Auto-detect backend
if [[ "${BUILD_BACKEND}" == "auto" ]]; then
  if command -v fpm > /dev/null 2>&1; then
    BUILD_BACKEND="fpm"
  elif command -v dpkg-buildpackage > /dev/null 2>&1; then
    BUILD_BACKEND="native"
  else
    echo "ERROR: Neither fpm nor dpkg-buildpackage found." >&2
    echo "Install fpm: gem install fpm" >&2
    exit 1
  fi
fi

mkdir -p "${OUTPUT_DIR}"

echo "Building ${PACKAGE_NAME}_${PACKAGE_VERSION}-${PACKAGE_RELEASE}_${PACKAGE_ARCH}.deb via ${BUILD_BACKEND}..."

case "${BUILD_BACKEND}" in

  fpm)
    # Verify fpm is available
    if ! command -v fpm > /dev/null 2>&1; then
      echo "ERROR: fpm not found. Install with: gem install fpm" >&2
      exit 1
    fi

    # Build a staging tree
    STAGING_DIR="$(mktemp -d)"
    trap 'rm -rf "${STAGING_DIR}"' EXIT

    # Install systemd unit
    install -d "${STAGING_DIR}/lib/systemd/system"
    install -m 0644 \
      "${PACKAGES_DIR}/systemd/legionio.service" \
      "${STAGING_DIR}/lib/systemd/system/legionio.service"

    # Install environment file
    install -d "${STAGING_DIR}/etc/default"
    install -m 0640 \
      "${PACKAGES_DIR}/debian/legionio.default" \
      "${STAGING_DIR}/etc/default/legionio"

    # Install main config
    install -d "${STAGING_DIR}/etc/legionio"
    install -m 0640 \
      "${PACKAGES_DIR}/config/legionio.conf" \
      "${STAGING_DIR}/etc/legionio/legionio.conf"

    # Install logrotate config
    install -d "${STAGING_DIR}/etc/logrotate.d"
    install -m 0644 \
      "${PACKAGES_DIR}/config/logrotate.conf" \
      "${STAGING_DIR}/etc/logrotate.d/legionio"

    fpm \
      --input-type  dir \
      --output-type deb \
      --name        "${PACKAGE_NAME}" \
      --version     "${PACKAGE_VERSION}" \
      --iteration   "${PACKAGE_RELEASE}" \
      --architecture "${PACKAGE_ARCH}" \
      --maintainer  "Matthew Iverson <matthewdiverson@gmail.com>" \
      --description "LegionIO async job engine" \
      --url         "https://github.com/LegionIO" \
      --license     "Apache-2.0 AND MIT" \
      --depends     "ruby >= 3.4" \
      --config-files "/etc/default/legionio" \
      --config-files "/etc/legionio/legionio.conf" \
      --config-files "/etc/logrotate.d/legionio" \
      --after-install  "${PACKAGES_DIR}/debian/postinst" \
      --before-remove  "${PACKAGES_DIR}/debian/prerm" \
      --after-remove   "${PACKAGES_DIR}/debian/postrm" \
      --package        "${OUTPUT_DIR}/${PACKAGE_NAME}_${PACKAGE_VERSION}-${PACKAGE_RELEASE}_${PACKAGE_ARCH}.deb" \
      --chdir          "${STAGING_DIR}" \
      .
    ;;

  native)
    # Verify dpkg-buildpackage is available
    if ! command -v dpkg-buildpackage > /dev/null 2>&1; then
      echo "ERROR: dpkg-buildpackage not found. Install debhelper on a Debian/Ubuntu host." >&2
      exit 1
    fi

    # Native build expects to run from the source root (parent of debian/)
    # We build in a temp dir to avoid polluting the working tree.
    BUILD_DIR="$(mktemp -d)"
    trap 'rm -rf "${BUILD_DIR}"' EXIT

    mkdir -p "${BUILD_DIR}/${PACKAGE_NAME}-${PACKAGE_VERSION}"
    cp -r "${PACKAGES_DIR}/debian" \
          "${BUILD_DIR}/${PACKAGE_NAME}-${PACKAGE_VERSION}/debian"
    cp -r "${PACKAGES_DIR}/config" \
          "${BUILD_DIR}/${PACKAGE_NAME}-${PACKAGE_VERSION}/config"
    cp -r "${PACKAGES_DIR}/systemd" \
          "${BUILD_DIR}/${PACKAGE_NAME}-${PACKAGE_VERSION}/systemd"

    (
      cd "${BUILD_DIR}/${PACKAGE_NAME}-${PACKAGE_VERSION}"
      dpkg-buildpackage -us -uc -b
    )

    cp "${BUILD_DIR}/${PACKAGE_NAME}_${PACKAGE_VERSION}-${PACKAGE_RELEASE}_${PACKAGE_ARCH}.deb" \
       "${OUTPUT_DIR}/"
    ;;

  *)
    echo "ERROR: Unknown backend '${BUILD_BACKEND}'. Use --fpm or --native." >&2
    exit 1
    ;;
esac

DEB_FILE="${OUTPUT_DIR}/${PACKAGE_NAME}_${PACKAGE_VERSION}-${PACKAGE_RELEASE}_${PACKAGE_ARCH}.deb"
if [[ -f "${DEB_FILE}" ]]; then
  echo "SUCCESS: ${DEB_FILE}"
else
  echo "ERROR: Expected output file not found: ${DEB_FILE}" >&2
  exit 1
fi
