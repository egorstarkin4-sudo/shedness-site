-- Add ban_reason column to public.profiles and protect it from self-modification

ALTER TABLE public.profiles
    ADD COLUMN IF NOT EXISTS ban_reason TEXT NOT NULL DEFAULT '';

CREATE OR REPLACE FUNCTION public.protect_profile_privileged_fields()
RETURNS TRIGGER AS $$
BEGIN
    IF (NEW.is_admin IS DISTINCT FROM OLD.is_admin) OR
       (NEW.subscription_active IS DISTINCT FROM OLD.subscription_active) OR
       (NEW.subscription_until IS DISTINCT FROM OLD.subscription_until) OR
       (NEW.subscription_expires_at IS DISTINCT FROM OLD.subscription_expires_at) OR
       (NEW.is_banned IS DISTINCT FROM OLD.is_banned) OR
       (NEW.ban_reason IS DISTINCT FROM OLD.ban_reason) OR
       (NEW.hwid IS DISTINCT FROM OLD.hwid) OR
       (NEW.uid IS DISTINCT FROM OLD.uid) OR
       (NEW.email IS DISTINCT FROM OLD.email) THEN

        IF auth.role() = 'service_role' THEN
            RETURN NEW;
        END IF;

        IF current_setting('app.allow_profile_admin_update', true) = 'true' THEN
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
