-- Politische Ausrichtung nur noch lokal (Art. 9 DSGVO).
-- Ab dieser App-Version sendet und liest die App political_leaning nicht mehr.
-- Diese Migration entfernt bereits gespeicherte Werte und hört auf, für neue
-- Konten einen Standardwert anzulegen. Die Spalte bleibt bestehen, damit
-- ältere App-Versionen beim Upsert nicht an einer fehlenden Spalte scheitern.

UPDATE public.profiles SET political_leaning = NULL WHERE political_leaning IS NOT NULL;

ALTER TABLE public.profiles ALTER COLUMN political_leaning DROP DEFAULT;

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  INSERT INTO public.profiles (id, email, historical_interests, onboarding_completed, last_synced_at)
  VALUES (new.id, new.email, '[]'::jsonb, false, now())
  ON CONFLICT (id) DO UPDATE
    SET email = excluded.email,
        updated_at = now();
  RETURN new;
END;
$$;
