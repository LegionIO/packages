#!/bin/bash
set -euo pipefail

# Build an .rpm package for LegionIO.
# Supports two backends:
#   1. fpm (recommended, works on any platform): gem install fpm
#   2. rpmbuild (RHEL/CentOS/Rocky native)
#
# Usage:
#   bash scripts/build-rpm.sh [--fpm|--native] [--version VERSION]
#
# Environment variables:
#   BUILD_BACKEND   fpm | native  (default: auto-detect)
#   PACKAGE_VERSION              (default: 1.4.107)
#   PACKAGE_RELEASE              (default: 1)
#   OUTPUT_DIR                   (default: ./dist)

PACKAGE_NAME="legionio"
PACKAGE_VERSION="${PACKAGE_VERSION:-1.4.107}"
PACKAGE_RELEASE="${PACKAGE_RELEASE:-1}"
PACKAGE_ARCH="noarch"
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
  elif command -v rpmbuild > /dev/null 2>&1; then
    BUILD_BACKEND="native"
  else
    echo "ERROR: Neither fpm nor rpmbuild found." >&2
    echo "Install fpm: gem install fpm" >&2
    echo "Or install rpmbuild: dnf install rpm-build (RHEL/CentOS/Rocky)" >&2
    exit 1
  fi
fi

mkdir -p "${OUTPUT_DIR}"

echo "Building ${PACKAGE_NAME}-${PACKAGE_VERSION}-${PACKAGE_RELEASE}.${PACKAGE_ARCH}.rpm via ${BUILD_BACKEND}..."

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
      --output-type rpm \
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
      --rpm-pre-install  "${PACKAGES_DIR}/rpm/scriptlets/pre.sh" \
      --after-install    "${PACKAGES_DIR}/rpm/scriptlets/post.sh" \
      --before-remove    "${PACKAGES_DIR}/rpm/scriptlets/preun.sh" \
      --after-remove     "${PACKAGES_DIR}/rpm/scriptlets/postun.sh" \
      --package          "${OUTPUT_DIR}/${PACKAGE_NAME}-${PACKAGE_VERSION}-${PACKAGE_RELEASE}.${PACKAGE_ARCH}.rpm" \
      --chdir            "${STAGING_DIR}" \
      . 2>/dev/null || \
    fpm \
      --input-type  dir \
      --output-type rpm \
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
      --package          "${OUTPUT_DIR}/${PACKAGE_NAME}-${PACKAGE_VERSION}-${PACKAGE_RELEASE}.${PACKAGE_ARCH}.rpm" \
      --chdir            "${STAGING_DIR}" \
      .
    ;;

  native)
    # Verify rpmbuild is available
    if ! command -v rpmbuild > /dev/null 2>&1; then
      echo "ERROR: rpmbuild not found." >&2
      echo "Install with: dnf install rpm-build (RHEL/CentOS/Rocky)" >&2
      exit 1
    fi

    # Set up rpmbuild tree
    RPMBUILD_DIR="$(mktemp -d)"
    trap 'rm -rf "${RPMBUILD_DIR}"' EXIT

    mkdir -p \
      "${RPMBUILD_DIR}/BUILD" \
      "${RPMBUILD_DIR}/BUILDROOT" \
      "${RPMBUILD_DIR}/RPMS" \
      "${RPMBUILD_DIR}/SOURCES" \
      "${RPMBUILD_DIR}/SPECS" \
      "${RPMBUILD_DIR}/SRPMS"

    # Copy source files into SOURCES
    cp "${PACKAGES_DIR}/systemd/legionio.service"   "${RPMBUILD_DIR}/SOURCES/"
    cp "${PACKAGES_DIR}/debian/legionio.default"    "${RPMBUILD_DIR}/SOURCES/"
    cp "${PACKAGES_DIR}/config/legionio.conf"       "${RPMBUILD_DIR}/SOURCES/"
    cp "${PACKAGES_DIR}/config/logrotate.conf"      "${RPMBUILD_DIR}/SOURCES/"

    # Copy spec with version override
    SPEC_FILE="${RPMBUILD_DIR}/SPECS/legionio.spec"
    sed "s/^Version:.*/Version:        ${PACKAGE_VERSION}/" \
        "${PACKAGES_DIR}/rpm/legionio.spec" | \
    sed "s/^Release:.*/Release:        ${PACKAGE_RELEASE}%{?dist}/" \
        > "${SPEC_FILE}"

    rpmbuild \
      --define "_topdir ${RPMBUILD_DIR}" \
      --define "_sourcedir ${RPMBUILD_DIR}/SOURCES" \
      -bb "${SPEC_FILE}"

    # Copy output RPM to dist/
    find "${RPMBUILD_DIR}/RPMS" \
      -name "${PACKAGE_NAME}-${PACKAGE_VERSION}-${PACKAGE_RELEASE}.*.rpm" \
      -exec cp {} "${OUTPUT_DIR}/" \;
    ;;

  *)
    echo "ERROR: Unknown backend '${BUILD_BACKEND}'. Use --fpm or --native." >&2
    exit 1
    ;;
esac

RPM_FILE="${OUTPUT_DIR}/${PACKAGE_NAME}-${PACKAGE_VERSION}-${PACKAGE_RELEASE}.${PACKAGE_ARCH}.rpm"
if [[ -f "${RPM_FILE}" ]]; then
  echo "SUCCESS: ${RPM_FILE}"
else
  # fpm may suffix with dist tag; find whatever was produced
  FOUND="$(find "${OUTPUT_DIR}" -name "${PACKAGE_NAME}-${PACKAGE_VERSION}*.rpm" | head -1)"
  if [[ -n "${FOUND}" ]]; then
    echo "SUCCESS: ${FOUND}"
  else
    echo "ERROR: No RPM output found in ${OUTPUT_DIR}" >&2
    exit 1
  fi
fi
