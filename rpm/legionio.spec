Name:           legionio
Version:        1.4.107
Release:        1%{?dist}
Summary:        LegionIO async job engine

License:        Apache-2.0 AND MIT
URL:            https://github.com/LegionIO
BuildArch:      noarch

Requires:       ruby >= 3.4
Recommends:     rabbitmq-server

%description
Extensible async job engine for Ruby. Schedules tasks, creates
relationships between services, and runs them concurrently via RabbitMQ.

The extension system (LEX) provides plugin-based integration with external
services. Extensions are gems named lex-* and are auto-discovered at boot.

Supported backends:
  - RabbitMQ (AMQP 0.9.1) for messaging
  - SQLite, PostgreSQL, or MySQL for persistence
  - Redis or Memcached for caching
  - HashiCorp Vault for secrets management

%prep
# Nothing to prep — pure Ruby gem installed via gem install

%build
# Nothing to build

%install
install -d %{buildroot}/lib/systemd/system
install -d %{buildroot}/etc/legionio
install -d %{buildroot}/etc/default
install -d %{buildroot}/etc/logrotate.d

install -m 0644 %{_sourcedir}/legionio.service \
    %{buildroot}/lib/systemd/system/legionio.service

install -m 0640 %{_sourcedir}/legionio.default \
    %{buildroot}/etc/default/legionio

install -m 0640 %{_sourcedir}/legionio.conf \
    %{buildroot}/etc/legionio/legionio.conf

install -m 0644 %{_sourcedir}/logrotate.conf \
    %{buildroot}/etc/logrotate.d/legionio

%pre
# Create legionio group if it does not exist
getent group legionio > /dev/null 2>&1 || \
    groupadd --system legionio

# Create legionio user if it does not exist
getent passwd legionio > /dev/null 2>&1 || \
    useradd \
        --system \
        --gid legionio \
        --home-dir /var/lib/legionio \
        --no-create-home \
        --shell /sbin/nologin \
        --comment "LegionIO Async Job Engine" \
        legionio

%post
# Create required runtime directories
install -d -m 0750 -o legionio -g legionio /var/lib/legionio
install -d -m 0750 -o legionio -g legionio /var/log/legionio

# Set ownership on config directory
chown root:legionio /etc/legionio
chmod 0750 /etc/legionio

# Protect env file
if [ -f /etc/default/legionio ]; then
    chown root:legionio /etc/default/legionio
    chmod 0640 /etc/default/legionio
fi

# Protect main config file
if [ -f /etc/legionio/legionio.conf ]; then
    chown root:legionio /etc/legionio/legionio.conf
    chmod 0640 /etc/legionio/legionio.conf
fi

# Reload systemd and enable the service
if command -v systemctl > /dev/null 2>&1; then
    systemctl daemon-reload || true
    systemctl enable legionio.service || true
fi

%preun
if [ "$1" -eq 0 ]; then
    # Final removal (not upgrade)
    if command -v systemctl > /dev/null 2>&1; then
        if systemctl is-active --quiet legionio.service; then
            systemctl stop legionio.service || true
        fi
        systemctl disable legionio.service || true
    fi
fi

%postun
if [ "$1" -eq 0 ]; then
    # Final removal (not upgrade): reload systemd
    if command -v systemctl > /dev/null 2>&1; then
        systemctl daemon-reload || true
    fi
fi

if [ "$1" -eq 0 ]; then
    # Purge data, log and config directories on full removal
    rm -rf /var/lib/legionio
    rm -rf /var/log/legionio
    rm -rf /etc/legionio

    # Remove legionio user and group
    getent passwd legionio > /dev/null 2>&1 && \
        userdel legionio || true
    getent group legionio > /dev/null 2>&1 && \
        groupdel legionio || true
fi

%files
%license /usr/share/doc/legionio/copyright
/lib/systemd/system/legionio.service
%config(noreplace) /etc/default/legionio
%config(noreplace) /etc/legionio/legionio.conf
/etc/logrotate.d/legionio

%changelog
* Fri Mar 21 2026 Matthew Iverson <matthewdiverson@gmail.com> - 1.4.107-1
- Initial RPM package release
- Installs LegionIO as a systemd service
- Creates legionio system user and required directories
- Ships default config at /etc/legionio/legionio.conf
- Ships environment file at /etc/default/legionio
