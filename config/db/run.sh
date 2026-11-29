#!/bin/sh
set -e
psql -v ON_ERROR_STOP=1 -f /migrations/00-bootstrap.sql
sh /migrations/02-migrate.sh
sh /migrations/01-inserts.sh
