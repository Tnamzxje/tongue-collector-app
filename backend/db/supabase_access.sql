-- The API uses a server-side database connection. PostgREST clients should
-- not have access to the application tables, including password hashes.
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.capture_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.image_metadata ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.quality_reports ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.users, public.capture_sessions, public.image_metadata,
    public.quality_reports FROM anon, authenticated;
