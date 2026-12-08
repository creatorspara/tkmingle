-- ==============================================================================
-- TKMingle: Fix Duplicate Broadcast Push Notifications & Enable Tea Post Alerts
-- Migration: 20261208000001_fix_duplicate_push_and_tea_notifications.sql
-- ==============================================================================

-- -----------------------------------------------------------------------------
-- 1. Expand notifications.type CHECK constraint to support tea_post & role_elevation
-- -----------------------------------------------------------------------------
ALTER TABLE public.notifications
    DROP CONSTRAINT IF EXISTS notifications_type_check;

ALTER TABLE public.notifications
    ADD CONSTRAINT notifications_type_check
    CHECK (type IN (
        'connection_request',
        'connection_accepted',
        'new_message',
        'circle_invite',
        'circle_post',
        'admin_notice',
        'verification_update',
        'tea_post',
        'role_elevation'
    ));

-- -----------------------------------------------------------------------------
-- 2. Prevent duplicate FCM push dispatch on batch broadcast notification types
--    (admin_notice is pushed directly by Broadcaster; tea_post is pushed in one
--     batch call by handle_new_tea_post)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.trg_fn_dispatch_push_notification()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'net', 'pg_temp'
AS $function$
DECLARE
    v_url TEXT := 'https://mwwjuibehscukzueykjc.supabase.co/functions/v1/notify-user';
    v_payload JSONB;
BEGIN
    IF NEW.type IN ('admin_notice', 'tea_post') THEN
        RETURN NEW;
    END IF;

    v_payload := jsonb_build_object(
        'type', TG_OP,
        'table', TG_TABLE_NAME,
        'schema', TG_TABLE_SCHEMA,
        'record', row_to_json(NEW)
    );

    PERFORM net.http_post(
        url := v_url,
        body := v_payload,
        params := '{}'::jsonb,
        headers := '{"Content-Type": "application/json"}'::jsonb,
        timeout_milliseconds := 5000
    );

    RETURN NEW;
EXCEPTION WHEN OTHERS THEN
    RETURN NEW;
END;
$function$;

-- -----------------------------------------------------------------------------
-- 3. Ensure get_active_device_tokens returns strictly one row per unique token
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_active_device_tokens()
RETURNS TABLE(user_id uuid, device_token text, platform text)
LANGUAGE sql
SECURITY DEFINER
AS $function$
  SELECT DISTINCT ON (device_token) user_id, device_token, platform
  FROM public.device_tokens
  WHERE device_token IS NOT NULL AND LENGTH(TRIM(device_token)) > 0
  ORDER BY device_token, updated_at DESC;
$function$;

-- -----------------------------------------------------------------------------
-- 4. Trigger Function: Notify All Campus Students When New Tea Is Posted
--    Respects anonymity by using anonymous_alias for anonymous posts and never
--    exposing author user_id to recipients' push payloads.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_tea_post()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'net', 'pg_temp'
AS $function$
DECLARE
    v_display_author TEXT;
    v_title TEXT;
    v_body TEXT;
    v_url TEXT := 'https://mwwjuibehscukzueykjc.supabase.co/functions/v1/notify-user';
    v_payload JSONB;
    r RECORD;
BEGIN
    IF NEW.author_type = 'anonymous' THEN
        v_display_author := COALESCE(NULLIF(TRIM(NEW.anonymous_alias), ''), 'Anonymous');
    ELSE
        v_display_author := COALESCE(NULLIF(TRIM(NEW.author_name), ''), 'A TKMCE Student');
    END IF;

    v_title := '☕ New Tea from ' || v_display_author;

    IF NEW.title IS NOT NULL AND LENGTH(TRIM(NEW.title)) > 0 THEN
        v_body := TRIM(NEW.title) || ' — ' || LEFT(TRIM(COALESCE(NEW.content, '')), 90);
    ELSE
        v_body := LEFT(TRIM(COALESCE(NEW.content, 'Fresh campus whisper just dropped!')), 120);
    END IF;

    -- Insert in-app notifications for all student profiles except the author
    INSERT INTO public.notifications (
        user_id,
        type,
        title,
        body,
        reference_id,
        is_read,
        created_at
    )
    SELECT
        p.id,
        'tea_post',
        v_title,
        v_body,
        NEW.id,
        FALSE,
        NOW()
    FROM public.profiles p
    WHERE NEW.user_id IS NULL OR p.id <> NEW.user_id;

    -- Dispatch exactly one FCM push request per distinct active user (excluding author)
    FOR r IN
        SELECT DISTINCT dt.user_id
        FROM public.device_tokens dt
        WHERE dt.device_token IS NOT NULL
          AND LENGTH(TRIM(dt.device_token)) > 0
          AND (NEW.user_id IS NULL OR dt.user_id <> NEW.user_id)
    LOOP
        v_payload := jsonb_build_object(
            'type', 'INSERT',
            'table', 'notifications',
            'schema', 'public',
            'record', jsonb_build_object(
                'user_id', r.user_id,
                'type', 'tea_post',
                'title', v_title,
                'body', v_body,
                'reference_id', NEW.id
            )
        );

        PERFORM net.http_post(
            url := v_url,
            body := v_payload,
            params := '{}'::jsonb,
            headers := '{"Content-Type": "application/json"}'::jsonb,
            timeout_milliseconds := 5000
        );
    END LOOP;

    RETURN NEW;
EXCEPTION WHEN OTHERS THEN
    RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_notify_new_tea_post ON public.tea_posts;
CREATE TRIGGER trg_notify_new_tea_post
    AFTER INSERT ON public.tea_posts
    FOR EACH ROW
    EXECUTE FUNCTION public.handle_new_tea_post();
