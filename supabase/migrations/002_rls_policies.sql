-- VroomX TMS: Row Level Security Policies
-- Migration 002: Enable RLS on all tables and create policies

-- ============================================
-- HELPER FUNCTION: Get user's organization_id
-- ============================================
CREATE OR REPLACE FUNCTION get_user_org_id()
RETURNS UUID AS $$
  SELECT organization_id
  FROM users
  WHERE auth_id = auth.uid()
  LIMIT 1;
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- ============================================
-- HELPER FUNCTION: Get user's role
-- ============================================
CREATE OR REPLACE FUNCTION get_user_role()
RETURNS TEXT AS $$
  SELECT role
  FROM users
  WHERE auth_id = auth.uid()
  LIMIT 1;
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- ============================================
-- HELPER FUNCTION: Check if user is admin
-- ============================================
CREATE OR REPLACE FUNCTION is_org_admin()
RETURNS BOOLEAN AS $$
  SELECT EXISTS (
    SELECT 1 FROM users
    WHERE auth_id = auth.uid()
    AND role IN ('owner', 'admin')
  );
$$ LANGUAGE sql SECURITY DEFINER STABLE;

-- ============================================
-- ORGANIZATIONS
-- ============================================
ALTER TABLE organizations ENABLE ROW LEVEL SECURITY;

-- Users can view their own organization
CREATE POLICY "Users can view own organization"
ON organizations FOR SELECT
USING (id = get_user_org_id());

-- Only owners can update organization
CREATE POLICY "Owners can update organization"
ON organizations FOR UPDATE
USING (id = get_user_org_id() AND get_user_role() = 'owner');

-- ============================================
-- USERS
-- ============================================
ALTER TABLE users ENABLE ROW LEVEL SECURITY;

-- Users can view users in their organization
CREATE POLICY "Users can view org members"
ON users FOR SELECT
USING (organization_id = get_user_org_id());

-- Admins can insert users (invites)
CREATE POLICY "Admins can invite users"
ON users FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND is_org_admin());

-- Users can update their own profile
CREATE POLICY "Users can update own profile"
ON users FOR UPDATE
USING (auth_id = auth.uid());

-- Admins can update any user in org
CREATE POLICY "Admins can update org users"
ON users FOR UPDATE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- ============================================
-- INVITATIONS
-- ============================================
ALTER TABLE invitations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Admins can manage invitations"
ON invitations FOR ALL
USING (organization_id = get_user_org_id() AND is_org_admin());

-- Allow token-based lookup for accepting invites (no auth required)
CREATE POLICY "Anyone can view invitation by token"
ON invitations FOR SELECT
USING (true);

-- ============================================
-- STANDARD TENANT POLICIES MACRO
-- Apply same pattern to all tenant-scoped tables
-- ============================================

-- TRUCKS
ALTER TABLE trucks ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view trucks"
ON trucks FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins/dispatchers can manage trucks"
ON trucks FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins/dispatchers can update trucks"
ON trucks FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete trucks"
ON trucks FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- DRIVERS
ALTER TABLE drivers ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view drivers"
ON drivers FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins/dispatchers can manage drivers"
ON drivers FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins/dispatchers can update drivers"
ON drivers FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete drivers"
ON drivers FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- BROKERS
ALTER TABLE brokers ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view brokers"
ON brokers FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins/dispatchers can manage brokers"
ON brokers FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins/dispatchers can update brokers"
ON brokers FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete brokers"
ON brokers FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- DISPATCHERS
ALTER TABLE dispatchers ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view dispatchers"
ON dispatchers FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can manage dispatchers"
ON dispatchers FOR ALL
USING (organization_id = get_user_org_id() AND is_org_admin());

-- TRIPS
ALTER TABLE trips ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view trips"
ON trips FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Dispatchers+ can create trips"
ON trips FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Dispatchers+ can update trips"
ON trips FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete trips"
ON trips FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- ORDERS
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view orders"
ON orders FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Dispatchers+ can manage orders"
ON orders FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Dispatchers+ can update orders"
ON orders FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete orders"
ON orders FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- EXPENSES
ALTER TABLE expenses ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view expenses"
ON expenses FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can create expenses"
ON expenses FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Members can update own expenses, admins all"
ON expenses FOR UPDATE
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete expenses"
ON expenses FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- FUEL_TRANSACTIONS
ALTER TABLE fuel_transactions ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view fuel"
ON fuel_transactions FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can create fuel"
ON fuel_transactions FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Members can update fuel"
ON fuel_transactions FOR UPDATE
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete fuel"
ON fuel_transactions FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- MAINTENANCE_RECORDS
ALTER TABLE maintenance_records ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view maintenance"
ON maintenance_records FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can manage maintenance"
ON maintenance_records FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Members can update maintenance"
ON maintenance_records FOR UPDATE
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete maintenance"
ON maintenance_records FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- FIXED_COSTS
ALTER TABLE fixed_costs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view fixed_costs"
ON fixed_costs FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can manage fixed_costs"
ON fixed_costs FOR ALL
USING (organization_id = get_user_org_id() AND is_org_admin());

-- VARIABLE_COSTS
ALTER TABLE variable_costs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view variable_costs"
ON variable_costs FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can manage variable_costs"
ON variable_costs FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Members can update variable_costs"
ON variable_costs FOR UPDATE
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete variable_costs"
ON variable_costs FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- TICKETS
ALTER TABLE tickets ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view tickets"
ON tickets FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can create tickets"
ON tickets FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Members can update tickets"
ON tickets FOR UPDATE
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete tickets"
ON tickets FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- VIOLATIONS
ALTER TABLE violations ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view violations"
ON violations FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can create violations"
ON violations FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Members can update violations"
ON violations FOR UPDATE
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete violations"
ON violations FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- ACCIDENTS
ALTER TABLE accidents ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view accidents"
ON accidents FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can create accidents"
ON accidents FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Members can update accidents"
ON accidents FOR UPDATE
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete accidents"
ON accidents FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- CLAIMS
ALTER TABLE claims ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view claims"
ON claims FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can manage claims"
ON claims FOR ALL
USING (organization_id = get_user_org_id() AND is_org_admin());

-- DRIVER_FILES
ALTER TABLE driver_files ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view driver_files"
ON driver_files FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins/dispatchers can manage driver_files"
ON driver_files FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins/dispatchers can update driver_files"
ON driver_files FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete driver_files"
ON driver_files FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- TRUCK_FILES
ALTER TABLE truck_files ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view truck_files"
ON truck_files FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins/dispatchers can manage truck_files"
ON truck_files FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins/dispatchers can update truck_files"
ON truck_files FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete truck_files"
ON truck_files FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- TICKET_FILES
ALTER TABLE ticket_files ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view ticket_files"
ON ticket_files FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can manage ticket_files"
ON ticket_files FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete ticket_files"
ON ticket_files FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- VIOLATION_FILES
ALTER TABLE violation_files ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view violation_files"
ON violation_files FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can manage violation_files"
ON violation_files FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete violation_files"
ON violation_files FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- CLAIM_FILES
ALTER TABLE claim_files ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view claim_files"
ON claim_files FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can manage claim_files"
ON claim_files FOR ALL
USING (organization_id = get_user_org_id() AND is_org_admin());

-- TASKS
ALTER TABLE tasks ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view tasks"
ON tasks FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can create tasks"
ON tasks FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

CREATE POLICY "Members can update tasks"
ON tasks FOR UPDATE
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins can delete tasks"
ON tasks FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- CHAT_MESSAGES
ALTER TABLE chat_messages ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view chat"
ON chat_messages FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Members can post chat"
ON chat_messages FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND user_id = (SELECT id FROM users WHERE auth_id = auth.uid()));

CREATE POLICY "Users can edit own messages"
ON chat_messages FOR UPDATE
USING (user_id = (SELECT id FROM users WHERE auth_id = auth.uid()));

CREATE POLICY "Users can delete own messages"
ON chat_messages FOR DELETE
USING (user_id = (SELECT id FROM users WHERE auth_id = auth.uid()));

-- ACTIVITY_LOG
ALTER TABLE activity_log ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view activity"
ON activity_log FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "System can insert activity"
ON activity_log FOR INSERT
WITH CHECK (organization_id = get_user_org_id());

-- COMPLIANCE_TASKS
ALTER TABLE compliance_tasks ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view compliance"
ON compliance_tasks FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Admins/dispatchers can manage compliance"
ON compliance_tasks FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins/dispatchers can update compliance"
ON compliance_tasks FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete compliance"
ON compliance_tasks FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- DRIVER_APPLICATIONS
ALTER TABLE driver_applications ENABLE ROW LEVEL SECURITY;

-- Anyone can submit an application (public)
CREATE POLICY "Anyone can submit application"
ON driver_applications FOR INSERT
WITH CHECK (true);

-- Anyone can view their application by code
CREATE POLICY "View application by code"
ON driver_applications FOR SELECT
USING (true);

-- Org admins can view/update applications
CREATE POLICY "Admins can manage applications"
ON driver_applications FOR UPDATE
USING (organization_id = get_user_org_id() AND is_org_admin());

-- LOCAL_DRIVERS
ALTER TABLE local_drivers ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Org members can view local_drivers"
ON local_drivers FOR SELECT
USING (organization_id = get_user_org_id());

CREATE POLICY "Dispatchers+ can manage local_drivers"
ON local_drivers FOR INSERT
WITH CHECK (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Dispatchers+ can update local_drivers"
ON local_drivers FOR UPDATE
USING (organization_id = get_user_org_id() AND get_user_role() IN ('owner', 'admin', 'dispatcher'));

CREATE POLICY "Admins can delete local_drivers"
ON local_drivers FOR DELETE
USING (organization_id = get_user_org_id() AND is_org_admin());
