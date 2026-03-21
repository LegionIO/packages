# LegionIO Package Scaffolding

APT (.deb) and RPM packaging for the LegionIO async job engine.

## Overview

These packaging artifacts install LegionIO as a system service on Debian/Ubuntu
and RHEL/CentOS/Rocky Linux hosts. The package assumes LegionIO and its gem
dependencies are already installed system-wide (e.g. via the Homebrew tap or a
pre-built Ruby environment).

## Directory Structure

```
packages/
├── debian/              # Debian/Ubuntu packaging metadata
│   ├── control          # Package metadata and dependencies
│   ├── rules            # Build rules
│   ├── changelog        # Debian changelog
│   ├── copyright        # License information
│   ├── legionio.service # systemd unit (installed into /lib/systemd/system/)
│   ├── legionio.default # Environment file (/etc/default/legionio)
│   ├── conffiles        # Declared config files (preserved on upgrade)
│   ├── postinst         # Post-install: user, dirs, systemd enable
│   ├── prerm            # Pre-remove: service stop/disable
│   └── postrm           # Post-remove: cleanup
├── rpm/
│   └── legionio.spec    # RPM spec file (mirrors deb package)
├── systemd/
│   └── legionio.service # Canonical systemd unit (copy source for both deb/rpm)
├── config/
│   ├── legionio.conf    # Default config (/etc/legionio/legionio.conf)
│   └── logrotate.conf   # Logrotate config (/etc/logrotate.d/legionio)
└── scripts/
    ├── build-deb.sh     # Build .deb via fpm or dpkg-buildpackage
    └── build-rpm.sh     # Build .rpm via fpm or rpmbuild
```

## Building

### Prerequisites

Both scripts support two build backends:

- **fpm** (recommended, cross-platform): `gem install fpm`
- **dpkg-buildpackage** (deb, Debian/Ubuntu native)
- **rpmbuild** (rpm, RHEL/CentOS/Rocky native)

### Build .deb

```bash
cd packages
bash scripts/build-deb.sh
```

Output: `packages/dist/legionio_1.4.107-1_all.deb`

### Build .rpm

```bash
cd packages
bash scripts/build-rpm.sh
```

Output: `packages/dist/legionio-1.4.107-1.noarch.rpm`

## Installation

```bash
# Debian/Ubuntu
sudo dpkg -i legionio_1.4.107-1_all.deb

# RHEL/CentOS/Rocky
sudo rpm -ivh legionio-1.4.107-1.noarch.rpm
# or
sudo dnf install ./legionio-1.4.107-1.noarch.rpm
```

## Post-Install

After installation:

1. Edit `/etc/legionio/legionio.conf` with your transport/database settings.
2. Edit `/etc/default/legionio` to set environment variables (Vault address, token, etc.).
3. Start the service: `sudo systemctl start legionio`
4. Check status: `sudo systemctl status legionio`
5. View logs: `sudo journalctl -u legionio -f`

## Files Installed

| Path | Purpose |
|------|---------|
| `/lib/systemd/system/legionio.service` | systemd unit |
| `/etc/default/legionio` | Environment variables (EnvironmentFile) |
| `/etc/legionio/legionio.conf` | Main configuration file |
| `/etc/logrotate.d/legionio` | Log rotation policy |
| `/var/lib/legionio/` | Data directory (owned by legionio user) |
| `/var/log/legionio/` | Log directory (owned by legionio user) |

## System User

The package creates a `legionio` system user and group with no login shell and
home directory `/var/lib/legionio`. The service runs as this user.

## Version

Package version: 1.4.107
LegionIO version: 1.4.107
