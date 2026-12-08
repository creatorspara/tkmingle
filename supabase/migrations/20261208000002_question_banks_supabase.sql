-- ==============================================================================
-- TKMingle: Academic Question Banks (Supabase Storage + Authenticated Metadata)
-- Migration: 20261208000002_question_banks_supabase.sql
-- ==============================================================================

-- 1. Create private Storage Bucket for Question Bank PDFs (authenticated access only)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
    'question-banks',
    'question-banks',
    FALSE,
    10485760,
    ARRAY['application/pdf']
)
ON CONFLICT (id) DO UPDATE
SET public = FALSE,
    file_size_limit = 10485760,
    allowed_mime_types = ARRAY['application/pdf'];

-- 2. Storage Object RLS Policies (Authenticated TKMCE students can read; Admins/Service Role manage)
DROP POLICY IF EXISTS "Authenticated users can read question banks" ON storage.objects;
CREATE POLICY "Authenticated users can read question banks"
    ON storage.objects
    FOR SELECT
    TO authenticated
    USING (bucket_id = 'question-banks');

DROP POLICY IF EXISTS "Admins can manage question banks" ON storage.objects;
CREATE POLICY "Admins can manage question banks"
    ON storage.objects
    FOR ALL
    TO authenticated
    USING (bucket_id = 'question-banks' AND public.is_admin(auth.uid()))
    WITH CHECK (bucket_id = 'question-banks' AND public.is_admin(auth.uid()));

-- 3. Question Banks Metadata Table
CREATE TABLE IF NOT EXISTS public.question_banks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    department TEXT NOT NULL,
    scheme TEXT NOT NULL,
    semester TEXT NOT NULL,
    course_code TEXT NOT NULL,
    course_name TEXT NOT NULL,
    file_name TEXT NOT NULL,
    storage_path TEXT UNIQUE NOT NULL,
    size_bytes INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_question_banks_dept_scheme_sem
    ON public.question_banks (department, scheme, semester);
CREATE INDEX IF NOT EXISTS idx_question_banks_course_code
    ON public.question_banks (course_code);

ALTER TABLE public.question_banks ENABLE ROW LEVEL SECURITY;

GRANT SELECT ON public.question_banks TO authenticated;
GRANT INSERT, UPDATE, DELETE ON public.question_banks TO authenticated;

DROP POLICY IF EXISTS "Authenticated users can read question bank catalog" ON public.question_banks;
CREATE POLICY "Authenticated users can read question bank catalog"
    ON public.question_banks
    FOR SELECT
    TO authenticated
    USING (true);

DROP POLICY IF EXISTS "Admins can manage question bank catalog" ON public.question_banks;
CREATE POLICY "Admins can manage question bank catalog"
    ON public.question_banks
    FOR ALL
    TO authenticated
    USING (public.is_admin(auth.uid()))
    WITH CHECK (public.is_admin(auth.uid()));
