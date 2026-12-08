#!/bin/bash
set -e
if [ ! -f /etc/ldap/slapd.d/cn=config.ldif ]; then
  echo "slapd slapd/internal/generated_adminpw password AdminLdapSegura2026" | debconf-set-selections
  echo "slapd slapd/internal/adminpw password AdminLdapSegura2026" | debconf-set-selections
  echo "slapd slapd/password2 password AdminLdapSegura2026" | debconf-set-selections
  echo "slapd slapd/password1 password AdminLdapSegura2026" | debconf-set-selections
  echo "slapd slapd/domain string empresa.local" | debconf-set-selections
  echo "slapd shared/organization string Empresa Local" | debconf-set-selections
  echo "slapd slapd/backend select MDB" | debconf-set-selections
  echo "slapd slapd/purge_database boolean true" | debconf-set-selections
  echo "slapd slapd/move_old_database boolean true" | debconf-set-selections
  dpkg-reconfigure -f noninteractive slapd
fi
exec /usr/sbin/slapd -h "ldap://0.0.0.0:389/" -u openldap -g openldap -d 256
