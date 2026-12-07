#!/bin/sh
set -e
DIR=/migrations/updates
PSQL="psql -v ON_ERROR_STOP=1"

for f in "$DIR"/*.sql; do
  [ -e "$f" ] || continue
  name=$(basename "$f")
  $PSQL -v name="$name" -v script="$(cat "$f")" <<'EOSQL'
INSERT INTO public.database_updates (id_dbupdate_status, script_name, script_sql)
SELECT s.id, :'name', :'script'
  FROM public.database_update_statuses s
 WHERE s.name = 'pending'
   AND NOT EXISTS (
         SELECT 1 FROM public.database_updates u
          WHERE u.script_name = :'name'
            AND u.id_dbupdate_status IN (
                  SELECT id FROM public.database_update_statuses
                   WHERE name IN ('pending', 'successful')));
EOSQL
done

ok=$($PSQL -tA -c "SELECT public.db_auto_schema_update()")
if [ "$ok" != "t" ]; then
  echo "Schema update failed; see database_updates.script_results" >&2
  exit 1
fi
echo "--> Schema updates applied."
