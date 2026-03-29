# packages: LegionIO System Packaging

**Repository Level 3 Documentation**
- **Parent**: `/Users/miverso2/rubymine/legion/CLAUDE.md`

## Purpose

APT (.deb) and RPM packaging artifacts for installing LegionIO as a system service on Debian/Ubuntu and RHEL/CentOS/Rocky Linux hosts. Assumes LegionIO and its gem dependencies are pre-installed (via Homebrew tap or a pre-built Ruby environment).

**GitHub**: https://github.com/LegionIO/packages
**Package version**: tracks LegionIO version (currently 1.5.20)

## Directory Structure

```
packages/
├── debian/               # Debian/Ubuntu packaging metadata
│   ├── control           # Package metadata and dependencies
│   ├── rules             # Build rules
│   ├── changelog         # Debian changelog
│   ├── copyright         # License information
│   ├── legionio.service  # systemd unit (installed into /lib/systemd/system/)
│   ├── legionio.default  # Environment file (/etc/default/legionio)
│   ├── conffiles         # Declared config files (preserved on upgrade)
│   ├── postinst          # Post-install: user, dirs, systemd enable
│   ├── prerm             # Pre-remove: service stop/disable
│   └── postrm            # Post-remove: cleanup
├── rpm/
│   └── legionio.spec     # RPM spec file (mirrors deb package)
├── systemd/
│   └── legionio.service  # Canonical systemd unit (copy source for both deb/rpm)
├── config/
│   ├── legionio.conf     # Default config (/etc/legionio/legionio.conf)
│   └── logrotate.conf    # Logrotate config (/etc/logrotate.d/legionio)
└── scripts/
    ├── build-deb.sh      # Build .deb via fpm or dpkg-buildpackage
    └── build-rpm.sh      # Build .rpm via fpm or rpmbuild
```

## Build Backends

Both scripts support two backends:
- **fpm** (recommended, cross-platform): `gem install fpm`
- **dpkg-buildpackage** (deb, Debian/Ubuntu native)
- **rpmbuild** (rpm, RHEL/CentOS/Rocky native)

## Files Installed by Package

| Path | Purpose |
|------|---------|
| `/lib/systemd/system/legionio.service` | systemd unit |
| `/etc/default/legionio` | Environment variables (EnvironmentFile) |
| `/etc/legionio/legionio.conf` | Main configuration file |
| `/etc/logrotate.d/legionio` | Log rotation policy |
| `/var/lib/legionio/` | Data directory (owned by `legionio` system user) |
| `/var/log/legionio/` | Log directory (owned by `legionio` system user) |

## System User

Packages create a `legionio` system user with no login shell, home `/var/lib/legionio`. The service runs as this user.

## Updating Package Version

When LegionIO version bumps, update the version string in:
- `debian/control` — `Version:` field
- `debian/changelog` — new changelog entry
- `rpm/legionio.spec` — `Version:` field
- `scripts/build-deb.sh` and `scripts/build-rpm.sh` — version variables

---

**Maintained By**: Matthew Iverson (@Esity)
