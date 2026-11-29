ALTER TABLE public.users ADD COLUMN IF NOT EXISTS deleted_at timestamptz;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
         WHERE table_schema = 'public'
           AND table_name   = 'users'
           AND column_name  = 'deleted'
    ) THEN
        UPDATE public.users
           SET deleted_at = now()
         WHERE deleted AND deleted_at IS NULL;

        ALTER TABLE public.users DROP COLUMN deleted;
    END IF;
END
$$;

DROP INDEX IF EXISTS public.ak_user_username_active;
DROP INDEX IF EXISTS public.ak_user_email_active;

CREATE UNIQUE INDEX ak_user_username_active
    ON public.users (username) WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX ak_user_email_active
    ON public.users (email) WHERE deleted_at IS NULL;
