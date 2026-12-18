ALTER TABLE public.challenge_instances
    ADD COLUMN IF NOT EXISTS last_used_at timestamptz NOT NULL DEFAULT now(),
    ADD COLUMN IF NOT EXISTS state        text        NOT NULL DEFAULT 'running'
        CONSTRAINT ck_ci_state CHECK (state IN ('running', 'stopping', 'stopped', 'removed'));

COMMENT ON COLUMN public.challenge_instances.last_used_at IS
'Last time the player used the environment (terminal ticket, open terminal session). Drives the idle stop.';
COMMENT ON COLUMN public.challenge_instances.state IS
'running = containers up; stopping = idle, stop job queued; stopped = stopped for inactivity, started again on next use; removed = containers deleted';

CREATE INDEX IF NOT EXISTS ix_challenge_instances_idle
    ON public.challenge_instances (last_used_at)
    WHERE state = 'running';

ALTER TABLE public.container_jobs
    DROP CONSTRAINT IF EXISTS ck_container_jobs_action,
    ADD  CONSTRAINT ck_container_jobs_action CHECK (action IN ('create', 'delete', 'stop'));
