-- Replace SECURITY DEFINER views with narrowly-scoped public projection tables.
-- Only public seller display names and aggregate rating totals are stored here.

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;
GRANT USAGE ON SCHEMA private TO postgres;

DROP VIEW IF EXISTS public.seller_public_profiles;
DROP VIEW IF EXISTS public.seller_rating_summary;

CREATE TABLE public.seller_public_profiles (
  id uuid PRIMARY KEY,
  full_name text
);
CREATE TABLE public.seller_rating_summary (
  seller_id uuid PRIMARY KEY,
  average_stars numeric(3,1) NOT NULL,
  rating_count integer NOT NULL CHECK (rating_count > 0)
);

ALTER TABLE public.seller_public_profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.seller_rating_summary ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.seller_public_profiles, public.seller_rating_summary FROM PUBLIC, anon, authenticated;
GRANT SELECT ON public.seller_public_profiles, public.seller_rating_summary TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.seller_public_profiles, public.seller_rating_summary TO service_role;

CREATE POLICY "Public can read seller display names"
ON public.seller_public_profiles FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "Public can read seller rating aggregates"
ON public.seller_rating_summary FOR SELECT TO anon, authenticated USING (true);

INSERT INTO public.seller_public_profiles (id, full_name)
SELECT p.id, NULLIF(BTRIM(p.full_name), '')
FROM public.profiles p
WHERE p.role = 'seller'
   OR EXISTS (SELECT 1 FROM public.products product WHERE product.seller_id = p.id AND product.is_active = true);

INSERT INTO public.seller_rating_summary (seller_id, average_stars, rating_count)
SELECT seller_id, ROUND(AVG(stars)::numeric, 1), COUNT(*)::integer
FROM public.seller_ratings
GROUP BY seller_id;

CREATE OR REPLACE FUNCTION private.refresh_seller_public_profile(p_seller_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  profile_row record;
BEGIN
  SELECT p.id, NULLIF(BTRIM(p.full_name), '') AS full_name, p.role
    INTO profile_row
  FROM public.profiles p
  WHERE p.id = p_seller_id;

  IF FOUND AND (
    profile_row.role = 'seller'
    OR EXISTS (SELECT 1 FROM public.products product WHERE product.seller_id = p_seller_id AND product.is_active = true)
  ) THEN
    INSERT INTO public.seller_public_profiles (id, full_name)
    VALUES (profile_row.id, profile_row.full_name)
    ON CONFLICT (id) DO UPDATE SET full_name = EXCLUDED.full_name;
  ELSE
    DELETE FROM public.seller_public_profiles WHERE id = p_seller_id;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION private.on_profile_public_projection_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM private.refresh_seller_public_profile(OLD.id);
    RETURN OLD;
  END IF;
  PERFORM private.refresh_seller_public_profile(NEW.id);
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION private.on_product_public_projection_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM private.refresh_seller_public_profile(OLD.seller_id);
    RETURN OLD;
  ELSIF TG_OP = 'UPDATE' THEN
    IF OLD.seller_id IS DISTINCT FROM NEW.seller_id THEN
      PERFORM private.refresh_seller_public_profile(OLD.seller_id);
    END IF;
    PERFORM private.refresh_seller_public_profile(NEW.seller_id);
    RETURN NEW;
  END IF;
  PERFORM private.refresh_seller_public_profile(NEW.seller_id);
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION private.refresh_seller_rating_summary(p_seller_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  avg_stars numeric(3,1);
  total_ratings integer;
BEGIN
  SELECT ROUND(AVG(r.stars)::numeric, 1), COUNT(*)::integer
    INTO avg_stars, total_ratings
  FROM public.seller_ratings r
  WHERE r.seller_id = p_seller_id;

  IF total_ratings > 0 THEN
    INSERT INTO public.seller_rating_summary (seller_id, average_stars, rating_count)
    VALUES (p_seller_id, avg_stars, total_ratings)
    ON CONFLICT (seller_id) DO UPDATE
      SET average_stars = EXCLUDED.average_stars,
          rating_count = EXCLUDED.rating_count;
  ELSE
    DELETE FROM public.seller_rating_summary WHERE seller_id = p_seller_id;
  END IF;
END;
$$;

CREATE OR REPLACE FUNCTION private.on_seller_rating_projection_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM private.refresh_seller_rating_summary(OLD.seller_id);
    RETURN OLD;
  ELSIF TG_OP = 'UPDATE' THEN
    IF OLD.seller_id IS DISTINCT FROM NEW.seller_id THEN
      PERFORM private.refresh_seller_rating_summary(OLD.seller_id);
    END IF;
    PERFORM private.refresh_seller_rating_summary(NEW.seller_id);
    RETURN NEW;
  END IF;
  PERFORM private.refresh_seller_rating_summary(NEW.seller_id);
  RETURN NEW;
END;
$$;

REVOKE ALL ON FUNCTION private.refresh_seller_public_profile(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.on_profile_public_projection_change() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.on_product_public_projection_change() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.refresh_seller_rating_summary(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION private.on_seller_rating_projection_change() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER seller_public_profiles_from_profiles
AFTER INSERT OR UPDATE OF full_name, role OR DELETE ON public.profiles
FOR EACH ROW EXECUTE FUNCTION private.on_profile_public_projection_change();

CREATE TRIGGER seller_public_profiles_from_products
AFTER INSERT OR UPDATE OF seller_id, is_active OR DELETE ON public.products
FOR EACH ROW EXECUTE FUNCTION private.on_product_public_projection_change();

CREATE TRIGGER seller_rating_summary_from_ratings
AFTER INSERT OR UPDATE OF seller_id, stars OR DELETE ON public.seller_ratings
FOR EACH ROW EXECUTE FUNCTION private.on_seller_rating_projection_change();
