#!/bin/sh
set -e
psql -v ON_ERROR_STOP=1 -f /migrations/00-bootstrap.sql
sh /migrations/01-migrate.sh
sh /migrations/02-inserts.sh
sh /migrations/03-chat.sh
