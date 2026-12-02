-- Sync public.admins <-> public.profiles.is_admin safely (PostgreSQL / Supabase SQL Editor compatible)
CREATE OR REPLACE FUNCTION public.protect_profile_privileged_fields()
RETURNS TRIGGER AS $$
BEGIN
    IF (NEW.is_admin IS DISTINCT FROM OLD.is_admin) OR
       (NEW.subscription_active IS DISTINCT FROM OLD.subscription_active) OR
       (NEW.subscription_until IS DISTINCT FROM OLD.subscription_until) OR
       (NEW.subscription_expires_at IS DISTINCT FROM OLD.subscription_expires_at) OR
       (NEW.is_banned IS DISTINCT FROM OLD.is_banned) OR
       (NEW.hwid IS DISTINCT FROM OLD.hwid) OR
       (NEW.uid IS DISTINCT FROM OLD.uid) OR
       (NEW.email IS DISTINCT FROM OLD.email) THEN

        IF auth.role() = 'service_role'
           OR current_user IN ('postgres', 'supabase_admin', 'service_role')
           OR current_setting('app.allow_profile_admin_update', true) = 'true' THEN
            RETURN NEW;
        END IF;

        RAISE EXCEPTION 'Access denied: cannot modify privileged profile columns' USING errcode = '42501';
    END IF;

    IF NEW.mc_nickname IS DISTINCT FROM OLD.mc_nickname THEN
        IF NEW.mc_nickname IS NULL OR LENGTH(TRIM(NEW.mc_nickname)) < 3 OR LENGTH(TRIM(NEW.mc_nickname)) > 16
           OR TRIM(NEW.mc_nickname) !~ '^[A-Za-z0-9_]{3,16}$' THEN
            RAISE EXCEPTION 'Invalid nickname format (3-16 alphanumeric/underscore)' USING errcode = '22023';
        END IF;
        NEW.mc_nickname := TRIM(NEW.mc_nickname);
    END IF;

    IF NEW.avatar_url IS DISTINCT FROM OLD.avatar_url AND NEW.avatar_url IS NOT NULL THEN
        IF NEW.avatar_url !~ '^(/assets/[A-Za-z0-9_.-]+\.(png|jpg|jpeg|webp)|https://[A-Za-z0-9.-]+/.+)$'
           OR LENGTH(NEW.avatar_url) > 300 THEN
            RAISE EXCEPTION 'Invalid avatar URL' USING errcode = '22023';
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth;

CREATE OR REPLACE FUNCTION public.sync_profile_admin_to_admins()
RETURNS TRIGGER AS $$
BEGIN
    IF pg_trigger_depth() > 1 THEN
        RETURN NEW;
    END IF;

    IF NEW.is_admin = TRUE THEN
        INSERT INTO public.admins (user_id, email, note)
        VALUES (NEW.id, NEW.email, 'Synced from profiles.is_admin')
        ON CONFLICT (user_id) DO UPDATE
        SET email = COALESCE(public.admins.email, EXCLUDED.email);
    ELSIF COALESCE(NEW.is_admin, FALSE) = FALSE AND COALESCE(OLD.is_admin, FALSE) = TRUE THEN
        DELETE FROM public.admins WHERE user_id = NEW.id;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

DROP TRIGGER IF EXISTS trg_sync_profile_admin_to_admins ON public.profiles;
CREATE TRIGGER trg_sync_profile_admin_to_admins
    AFTER INSERT OR UPDATE OF is_admin ON public.profiles
    FOR EACH ROW EXECUTE FUNCTION public.sync_profile_admin_to_admins();

CREATE OR REPLACE FUNCTION public.sync_admins_to_profile_flag()
RETURNS TRIGGER AS $$
BEGIN
    IF pg_trigger_depth() > 1 THEN
        RETURN COALESCE(NEW, OLD);
    END IF;

    PERFORM set_config('app.allow_profile_admin_update', 'true', true);
    IF TG_OP = 'DELETE' THEN
        UPDATE public.profiles SET is_admin = FALSE WHERE id = OLD.user_id;
        RETURN OLD;
    ELSE
        UPDATE public.profiles SET is_admin = TRUE WHERE id = NEW.user_id;
        RETURN NEW;
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

DROP TRIGGER IF EXISTS trg_sync_admins_to_profile_flag ON public.admins;
CREATE TRIGGER trg_sync_admins_to_profile_flag
    AFTER INSERT OR DELETE ON public.admins
    FOR EACH ROW EXECUTE FUNCTION public.sync_admins_to_profile_flag();

-- Backfill existing profiles.is_admin = TRUE into public.admins and vice versa
INSERT INTO public.admins (user_id, email, note)
SELECT p.id, p.email, 'Backfilled from profiles.is_admin'
FROM public.profiles p
WHERE p.is_admin = TRUE
ON CONFLICT (user_id) DO NOTHING;

DO $$
BEGIN
    PERFORM set_config('app.allow_profile_admin_update', 'true', true);
    UPDATE public.profiles p
    SET is_admin = TRUE
    FROM public.admins a
    WHERE p.id = a.user_id AND COALESCE(p.is_admin, FALSE) = FALSE;
END $$;
