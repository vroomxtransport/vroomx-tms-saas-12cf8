-- VroomX TMS: Authentication Functions
-- Migration 003: Functions for signup, organization creation, and invitations

-- ============================================
-- FUNCTION: Create organization and admin user on signup
-- Called after Supabase auth.users insert
-- ============================================
CREATE OR REPLACE FUNCTION handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
  org_name TEXT;
  org_slug TEXT;
  org_id UUID;
  invite_org_id UUID;
  invite_role TEXT;
BEGIN
  -- Check if user was invited
  SELECT organization_id, role INTO invite_org_id, invite_role
  FROM invitations
  WHERE email = NEW.email
  AND expires_at > now()
  AND accepted_at IS NULL
  ORDER BY created_at DESC
  LIMIT 1;

  IF invite_org_id IS NOT NULL THEN
    -- User was invited - join existing organization
    INSERT INTO users (auth_id, organization_id, email, name, role, status)
    VALUES (
      NEW.id,
      invite_org_id,
      NEW.email,
      COALESCE(NEW.raw_user_meta_data->>'name', split_part(NEW.email, '@', 1)),
      COALESCE(invite_role, 'member'),
      'active'
    );

    -- Mark invitation as accepted
    UPDATE invitations
    SET accepted_at = now()
    WHERE email = NEW.email AND organization_id = invite_org_id;
  ELSE
    -- New user - create new organization
    org_name := COALESCE(
      NEW.raw_user_meta_data->>'company_name',
      split_part(NEW.email, '@', 1) || '''s Company'
    );

    -- Generate unique slug
    org_slug := lower(regexp_replace(org_name, '[^a-zA-Z0-9]+', '-', 'g'));
    org_slug := org_slug || '-' || substr(md5(random()::text), 1, 6);

    -- Create organization
    INSERT INTO organizations (name, slug)
    VALUES (org_name, org_slug)
    RETURNING id INTO org_id;

    -- Create user as owner
    INSERT INTO users (auth_id, organization_id, email, name, role, status)
    VALUES (
      NEW.id,
      org_id,
      NEW.email,
      COALESCE(NEW.raw_user_meta_data->>'name', split_part(NEW.email, '@', 1)),
      'owner',
      'active'
    );
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Trigger on auth.users insert
DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION handle_new_user();

-- ============================================
-- FUNCTION: Create invitation
-- ============================================
CREATE OR REPLACE FUNCTION create_invitation(
  p_email TEXT,
  p_role TEXT DEFAULT 'member'
)
RETURNS TABLE(invitation_id UUID, token TEXT) AS $$
DECLARE
  v_org_id UUID;
  v_user_id UUID;
  v_invitation_id UUID;
  v_token TEXT;
BEGIN
  -- Get current user's org
  SELECT id, organization_id INTO v_user_id, v_org_id
  FROM users
  WHERE auth_id = auth.uid();

  IF v_org_id IS NULL THEN
    RAISE EXCEPTION 'User not found';
  END IF;

  -- Check if user is admin
  IF NOT is_org_admin() THEN
    RAISE EXCEPTION 'Only admins can invite users';
  END IF;

  -- Check if email already in org
  IF EXISTS (SELECT 1 FROM users WHERE email = p_email AND organization_id = v_org_id) THEN
    RAISE EXCEPTION 'User already in organization';
  END IF;

  -- Check for existing pending invitation
  IF EXISTS (
    SELECT 1 FROM invitations
    WHERE email = p_email
    AND organization_id = v_org_id
    AND expires_at > now()
    AND accepted_at IS NULL
  ) THEN
    RAISE EXCEPTION 'Pending invitation already exists for this email';
  END IF;

  -- Create invitation
  INSERT INTO invitations (organization_id, email, role, invited_by)
  VALUES (v_org_id, p_email, p_role, v_user_id)
  RETURNING id, invitations.token INTO v_invitation_id, v_token;

  RETURN QUERY SELECT v_invitation_id, v_token;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- FUNCTION: Get invitation details by token
-- ============================================
CREATE OR REPLACE FUNCTION get_invitation(p_token TEXT)
RETURNS TABLE(
  invitation_id UUID,
  email TEXT,
  role TEXT,
  organization_name TEXT,
  expires_at TIMESTAMPTZ,
  is_expired BOOLEAN,
  is_accepted BOOLEAN
) AS $$
BEGIN
  RETURN QUERY
  SELECT
    i.id,
    i.email,
    i.role,
    o.name,
    i.expires_at,
    i.expires_at < now(),
    i.accepted_at IS NOT NULL
  FROM invitations i
  JOIN organizations o ON o.id = i.organization_id
  WHERE i.token = p_token;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- FUNCTION: Get current user details
-- ============================================
CREATE OR REPLACE FUNCTION get_current_user()
RETURNS TABLE(
  user_id UUID,
  email TEXT,
  name TEXT,
  role TEXT,
  organization_id UUID,
  organization_name TEXT,
  organization_slug TEXT,
  subscription_tier TEXT
) AS $$
BEGIN
  RETURN QUERY
  SELECT
    u.id,
    u.email,
    u.name,
    u.role,
    u.organization_id,
    o.name,
    o.slug,
    o.subscription_tier
  FROM users u
  JOIN organizations o ON o.id = u.organization_id
  WHERE u.auth_id = auth.uid();
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- FUNCTION: Update last login
-- ============================================
CREATE OR REPLACE FUNCTION update_last_login()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE users
  SET last_login_at = now()
  WHERE auth_id = NEW.id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Note: This would need to be triggered on login events
-- Supabase doesn't have a built-in trigger for this
-- Can be called manually from client on login

-- ============================================
-- FUNCTION: Log activity
-- ============================================
CREATE OR REPLACE FUNCTION log_activity(
  p_action TEXT,
  p_entity_type TEXT DEFAULT NULL,
  p_entity_id UUID DEFAULT NULL,
  p_details JSONB DEFAULT '{}'
)
RETURNS UUID AS $$
DECLARE
  v_user_id UUID;
  v_org_id UUID;
  v_log_id UUID;
BEGIN
  SELECT id, organization_id INTO v_user_id, v_org_id
  FROM users
  WHERE auth_id = auth.uid();

  INSERT INTO activity_log (organization_id, user_id, action, entity_type, entity_id, details)
  VALUES (v_org_id, v_user_id, p_action, p_entity_type, p_entity_id, p_details)
  RETURNING id INTO v_log_id;

  RETURN v_log_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- FUNCTION: Generate next trip number
-- ============================================
CREATE OR REPLACE FUNCTION generate_trip_number()
RETURNS TEXT AS $$
DECLARE
  v_org_id UUID;
  v_count INTEGER;
  v_prefix TEXT;
BEGIN
  v_org_id := get_user_org_id();

  SELECT COUNT(*) + 1 INTO v_count
  FROM trips
  WHERE organization_id = v_org_id;

  RETURN 'TRP-' || to_char(now(), 'YYMM') || '-' || lpad(v_count::TEXT, 4, '0');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================
-- FUNCTION: Generate next order number
-- ============================================
CREATE OR REPLACE FUNCTION generate_order_number()
RETURNS TEXT AS $$
DECLARE
  v_org_id UUID;
  v_count INTEGER;
BEGIN
  v_org_id := get_user_org_id();

  SELECT COUNT(*) + 1 INTO v_count
  FROM orders
  WHERE organization_id = v_org_id;

  RETURN 'ORD-' || to_char(now(), 'YYMM') || '-' || lpad(v_count::TEXT, 4, '0');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;
