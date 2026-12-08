-- ==============================================================================
-- TKMingle v3.0: Campus Circle Events, Club Head Nominations & Join Codes
-- Migration: 20261124000001_v3_circles_events_and_clubheads.sql
-- ==============================================================================

-- -----------------------------------------------------------------------------
-- 1. Club Head Requests Table
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.circle_head_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    circle_id UUID NOT NULL REFERENCES public.circles(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    reason TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reviewed_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_circle_head_requests_circle ON public.circle_head_requests(circle_id);
CREATE INDEX IF NOT EXISTS idx_circle_head_requests_user ON public.circle_head_requests(user_id);
CREATE INDEX IF NOT EXISTS idx_circle_head_requests_status ON public.circle_head_requests(status);

-- -----------------------------------------------------------------------------
-- 2. Circle Events Table
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.circle_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    circle_id UUID NOT NULL REFERENCES public.circles(id) ON DELETE CASCADE,
    created_by UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    venue TEXT NOT NULL DEFAULT 'TKMCE Campus',
    banner_url TEXT,
    start_time TIMESTAMPTZ NOT NULL,
    end_time TIMESTAMPTZ NOT NULL,
    join_code VARCHAR(16) UNIQUE NOT NULL,
    status TEXT NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'live', 'completed', 'cancelled')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_circle_events_circle ON public.circle_events(circle_id, start_time ASC);
CREATE INDEX IF NOT EXISTS idx_circle_events_join_code ON public.circle_events(UPPER(join_code));

-- -----------------------------------------------------------------------------
-- 3. Circle Event Attendees Table
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.circle_event_attendees (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.circle_events(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    custom_reminder_minutes INT NOT NULL DEFAULT 15,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT unique_event_attendee UNIQUE (event_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_circle_event_attendees_event ON public.circle_event_attendees(event_id);
CREATE INDEX IF NOT EXISTS idx_circle_event_attendees_user ON public.circle_event_attendees(user_id);

-- -----------------------------------------------------------------------------
-- 4. Enable RLS and Grants
-- -----------------------------------------------------------------------------
ALTER TABLE public.circle_head_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circle_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circle_event_attendees ENABLE ROW LEVEL SECURITY;

GRANT SELECT, INSERT, UPDATE, DELETE ON public.circle_head_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.circle_events TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.circle_event_attendees TO authenticated;

-- Policies for circle_head_requests
DROP POLICY IF EXISTS "Head requests select" ON public.circle_head_requests;
CREATE POLICY "Head requests select" ON public.circle_head_requests
    FOR SELECT TO authenticated
    USING (user_id = auth.uid() OR public.is_admin(auth.uid()));

DROP POLICY IF EXISTS "Head requests insert" ON public.circle_head_requests;
CREATE POLICY "Head requests insert" ON public.circle_head_requests
    FOR INSERT TO authenticated
    WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "Head requests update" ON public.circle_head_requests;
CREATE POLICY "Head requests update" ON public.circle_head_requests
    FOR UPDATE TO authenticated
    USING (public.is_admin(auth.uid()))
    WITH CHECK (public.is_admin(auth.uid()));

-- Policies for circle_events
DROP POLICY IF EXISTS "Circle events select" ON public.circle_events;
CREATE POLICY "Circle events select" ON public.circle_events
    FOR SELECT TO authenticated
    USING (true);

DROP POLICY IF EXISTS "Circle events insert" ON public.circle_events;
CREATE POLICY "Circle events insert" ON public.circle_events
    FOR INSERT TO authenticated
    WITH CHECK (
        public.is_admin(auth.uid()) OR EXISTS (
            SELECT 1 FROM public.circle_members
            WHERE circle_id = circle_events.circle_id
              AND user_id = auth.uid()
              AND role IN ('lead', 'club_head', 'admin')
        )
    );

-- Policies for circle_event_attendees
DROP POLICY IF EXISTS "Attendees select" ON public.circle_event_attendees;
CREATE POLICY "Attendees select" ON public.circle_event_attendees
    FOR SELECT TO authenticated
    USING (true);

DROP POLICY IF EXISTS "Attendees insert" ON public.circle_event_attendees;
CREATE POLICY "Attendees insert" ON public.circle_event_attendees
    FOR INSERT TO authenticated
    WITH CHECK (user_id = auth.uid());

DROP POLICY IF EXISTS "Attendees delete" ON public.circle_event_attendees;
CREATE POLICY "Attendees delete" ON public.circle_event_attendees
    FOR DELETE TO authenticated
    USING (user_id = auth.uid() OR public.is_admin(auth.uid()));

-- -----------------------------------------------------------------------------
-- 5. RPC: Join Circle Event by Code
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.join_circle_event_by_code(
    p_code TEXT,
    p_custom_reminder_minutes INT DEFAULT 15
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_event RECORD;
    v_uid UUID := auth.uid();
    v_attendee_id UUID;
    v_circle_name TEXT;
    v_attendee_count INT;
BEGIN
    IF v_uid IS NULL THEN
        RAISE EXCEPTION 'Not authenticated';
    END IF;

    -- Lookup event by normalized uppercase code
    SELECT e.*, c.name as circle_name
    INTO v_event
    FROM public.circle_events e
    JOIN public.circles c ON c.id = e.circle_id
    WHERE UPPER(TRIM(e.join_code)) = UPPER(TRIM(p_code))
      AND e.status <> 'cancelled';

    IF v_event.id IS NULL THEN
        RAISE EXCEPTION 'Event not found or code is invalid';
    END IF;

    -- Automatically join circle if user is not already a member
    INSERT INTO public.circle_members (circle_id, user_id, role, joined_at)
    VALUES (v_event.circle_id, v_uid, 'member', NOW())
    ON CONFLICT (circle_id, user_id) DO NOTHING;

    -- Register attendance
    INSERT INTO public.circle_event_attendees (event_id, user_id, custom_reminder_minutes, joined_at)
    VALUES (v_event.id, v_uid, COALESCE(p_custom_reminder_minutes, 15), NOW())
    ON CONFLICT (event_id, user_id)
    DO UPDATE SET custom_reminder_minutes = EXCLUDED.custom_reminder_minutes
    RETURNING id INTO v_attendee_id;

    -- Count total attendees
    SELECT COUNT(*) INTO v_attendee_count
    FROM public.circle_event_attendees
    WHERE event_id = v_event.id;

    RETURN jsonb_build_object(
        'event_id', v_event.id,
        'circle_id', v_event.circle_id,
        'circle_name', v_event.circle_name,
        'title', v_event.title,
        'description', v_event.description,
        'venue', v_event.venue,
        'start_time', v_event.start_time,
        'end_time', v_event.end_time,
        'join_code', v_event.join_code,
        'attendee_count', v_attendee_count,
        'is_attending', TRUE,
        'custom_reminder_minutes', p_custom_reminder_minutes
    );
END;
$$;

-- -----------------------------------------------------------------------------
-- 6. RPC: Approve Club Head Role (Admin Only)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.approve_club_head(
    p_request_id UUID,
    p_approve BOOLEAN
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
    v_req RECORD;
    v_circle_name TEXT;
BEGIN
    IF NOT public.is_admin(auth.uid()) THEN
        RAISE EXCEPTION 'Admin privileges required';
    END IF;

    SELECT r.*, c.name as circle_name
    INTO v_req
    FROM public.circle_head_requests r
    JOIN public.circles c ON c.id = r.circle_id
    WHERE r.id = p_request_id;

    IF v_req.id IS NULL THEN
        RAISE EXCEPTION 'Request not found';
    END IF;

    IF p_approve THEN
        -- Update request
        UPDATE public.circle_head_requests
        SET status = 'approved',
            reviewed_by = auth.uid(),
            reviewed_at = NOW()
        WHERE id = p_request_id;

        -- Promote circle member to lead / club_head
        INSERT INTO public.circle_members (circle_id, user_id, role, joined_at)
        VALUES (v_req.circle_id, v_req.user_id, 'lead', NOW())
        ON CONFLICT (circle_id, user_id)
        DO UPDATE SET role = 'lead';

        -- Send notification to user
        INSERT INTO public.notifications (
            user_id,
            type,
            title,
            body,
            reference_id,
            is_read,
            created_at
        ) VALUES (
            v_req.user_id,
            'role_elevation',
            '🎉 Approved as Club Head!',
            'You are now approved as Club Head for ' || v_req.circle_name || '. You can now log events & share join codes.',
            v_req.circle_id::text,
            FALSE,
            NOW()
        );
    ELSE
        UPDATE public.circle_head_requests
        SET status = 'rejected',
            reviewed_by = auth.uid(),
            reviewed_at = NOW()
        WHERE id = p_request_id;
    END IF;

    RETURN jsonb_build_object('success', TRUE, 'status', CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END);
END;
$$;
