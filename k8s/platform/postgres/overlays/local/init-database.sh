#!/bin/sh
set -eu

create() {
  name="$1"
  password="$2"
  psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" \
    -v name="$name" -v password="$password" <<'SQL'
CREATE ROLE :"name" LOGIN PASSWORD :'password';
CREATE DATABASE :"name" OWNER :"name";
REVOKE ALL ON DATABASE :"name" FROM PUBLIC;
SQL
}

create creator "$CREATOR_DB_PASSWORD"
create membership "$MEMBERSHIP_DB_PASSWORD"
create moderation "$MODERATION_DB_PASSWORD"
create keycloak "$KEYCLOAK_DB_PASSWORD"
