-- VroomX TMS: Multi-Tenant Database Schema
-- Migration 001: Organizations & Core Tables

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================
-- ORGANIZATIONS (Tenants)
-- ============================================
CREATE TABLE organizations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name TEXT NOT NULL,
  slug TEXT UNIQUE NOT NULL,
  logo_url TEXT,
  settings JSONB DEFAULT '{}',
  subscription_tier TEXT DEFAULT 'trial' CHECK (subscription_tier IN ('trial', 'starter', 'professional', 'enterprise')),
  subscription_status TEXT DEFAULT 'active' CHECK (subscription_status IN ('active', 'past_due', 'cancelled', 'suspended')),
  trial_ends_at TIMESTAMPTZ DEFAULT (now() + interval '14 days'),
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- ============================================
-- USERS (with organization membership)
-- ============================================
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  auth_id UUID UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  name TEXT,
  role TEXT DEFAULT 'member' CHECK (role IN ('owner', 'admin', 'dispatcher', 'driver', 'member')),
  phone TEXT,
  avatar_url TEXT,
  status TEXT DEFAULT 'active' CHECK (status IN ('active', 'invited', 'suspended')),
  last_login_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- Index for faster lookups
CREATE INDEX idx_users_org ON users(organization_id);
CREATE INDEX idx_users_auth ON users(auth_id);
CREATE INDEX idx_users_email ON users(email);

-- ============================================
-- INVITATIONS (for team invites)
-- ============================================
CREATE TABLE invitations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  email TEXT NOT NULL,
  role TEXT DEFAULT 'member',
  invited_by UUID REFERENCES users(id),
  token TEXT UNIQUE NOT NULL DEFAULT encode(gen_random_bytes(32), 'hex'),
  expires_at TIMESTAMPTZ DEFAULT (now() + interval '7 days'),
  accepted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_invitations_token ON invitations(token);
CREATE INDEX idx_invitations_org ON invitations(organization_id);

-- ============================================
-- TRUCKS
-- ============================================
CREATE TABLE trucks (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  unit_number TEXT NOT NULL,
  vin TEXT,
  make TEXT,
  model TEXT,
  year INTEGER,
  license_plate TEXT,
  license_state TEXT,
  status TEXT DEFAULT 'active' CHECK (status IN ('active', 'maintenance', 'inactive', 'sold')),
  ownership_type TEXT CHECK (ownership_type IN ('owned', 'leased', 'rented')),
  current_mileage INTEGER,
  fuel_type TEXT DEFAULT 'diesel',
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(organization_id, unit_number)
);

CREATE INDEX idx_trucks_org ON trucks(organization_id);

-- ============================================
-- DRIVERS
-- ============================================
CREATE TABLE drivers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  user_id UUID REFERENCES users(id),
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL,
  email TEXT,
  phone TEXT,
  cdl_number TEXT,
  cdl_state TEXT,
  cdl_expiration DATE,
  medical_card_expiration DATE,
  hire_date DATE,
  termination_date DATE,
  status TEXT DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'terminated', 'on_leave')),
  pay_type TEXT CHECK (pay_type IN ('per_mile', 'percentage', 'hourly', 'salary')),
  pay_rate DECIMAL(10,2),
  home_address TEXT,
  home_city TEXT,
  home_state TEXT,
  home_zip TEXT,
  emergency_contact_name TEXT,
  emergency_contact_phone TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_drivers_org ON drivers(organization_id);

-- ============================================
-- BROKERS
-- ============================================
CREATE TABLE brokers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  mc_number TEXT,
  contact_name TEXT,
  email TEXT,
  phone TEXT,
  address TEXT,
  city TEXT,
  state TEXT,
  zip TEXT,
  payment_terms INTEGER DEFAULT 30,
  credit_limit DECIMAL(12,2),
  status TEXT DEFAULT 'active' CHECK (status IN ('active', 'inactive', 'blacklisted')),
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_brokers_org ON brokers(organization_id);

-- ============================================
-- DISPATCHERS
-- ============================================
CREATE TABLE dispatchers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  user_id UUID REFERENCES users(id),
  name TEXT NOT NULL,
  email TEXT,
  phone TEXT,
  commission_rate DECIMAL(5,2),
  status TEXT DEFAULT 'active',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_dispatchers_org ON dispatchers(organization_id);

-- ============================================
-- TRIPS
-- ============================================
CREATE TABLE trips (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  trip_number TEXT NOT NULL,
  truck_id UUID REFERENCES trucks(id),
  driver_id UUID REFERENCES drivers(id),
  broker_id UUID REFERENCES brokers(id),
  dispatcher_id UUID REFERENCES dispatchers(id),
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'dispatched', 'in_transit', 'delivered', 'completed', 'cancelled')),
  -- Pickup details
  pickup_location TEXT,
  pickup_city TEXT,
  pickup_state TEXT,
  pickup_zip TEXT,
  pickup_date DATE,
  pickup_time TIME,
  -- Delivery details
  delivery_location TEXT,
  delivery_city TEXT,
  delivery_state TEXT,
  delivery_zip TEXT,
  delivery_date DATE,
  delivery_time TIME,
  -- Financials
  rate DECIMAL(12,2),
  rate_type TEXT CHECK (rate_type IN ('flat', 'per_mile')),
  miles INTEGER,
  fuel_surcharge DECIMAL(10,2) DEFAULT 0,
  accessorials DECIMAL(10,2) DEFAULT 0,
  total_revenue DECIMAL(12,2),
  -- Load details
  commodity TEXT,
  weight INTEGER,
  reference_number TEXT,
  bol_number TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(organization_id, trip_number)
);

CREATE INDEX idx_trips_org ON trips(organization_id);
CREATE INDEX idx_trips_status ON trips(organization_id, status);
CREATE INDEX idx_trips_driver ON trips(driver_id);
CREATE INDEX idx_trips_truck ON trips(truck_id);

-- ============================================
-- ORDERS
-- ============================================
CREATE TABLE orders (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  order_number TEXT NOT NULL,
  trip_id UUID REFERENCES trips(id),
  customer_name TEXT,
  customer_reference TEXT,
  status TEXT DEFAULT 'pending',
  pickup_address TEXT,
  pickup_city TEXT,
  pickup_state TEXT,
  pickup_date DATE,
  delivery_address TEXT,
  delivery_city TEXT,
  delivery_state TEXT,
  delivery_date DATE,
  commodity TEXT,
  weight INTEGER,
  pieces INTEGER,
  special_instructions TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now(),
  UNIQUE(organization_id, order_number)
);

CREATE INDEX idx_orders_org ON orders(organization_id);

-- ============================================
-- EXPENSES
-- ============================================
CREATE TABLE expenses (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  trip_id UUID REFERENCES trips(id),
  truck_id UUID REFERENCES trucks(id),
  driver_id UUID REFERENCES drivers(id),
  category TEXT NOT NULL,
  description TEXT,
  amount DECIMAL(10,2) NOT NULL,
  date DATE NOT NULL,
  vendor TEXT,
  receipt_url TEXT,
  reimbursable BOOLEAN DEFAULT false,
  reimbursed BOOLEAN DEFAULT false,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_expenses_org ON expenses(organization_id);
CREATE INDEX idx_expenses_date ON expenses(organization_id, date);

-- ============================================
-- FUEL TRANSACTIONS
-- ============================================
CREATE TABLE fuel_transactions (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  truck_id UUID REFERENCES trucks(id),
  driver_id UUID REFERENCES drivers(id),
  trip_id UUID REFERENCES trips(id),
  date DATE NOT NULL,
  location TEXT,
  city TEXT,
  state TEXT,
  gallons DECIMAL(10,3) NOT NULL,
  price_per_gallon DECIMAL(6,3) NOT NULL,
  total_amount DECIMAL(10,2) NOT NULL,
  odometer INTEGER,
  fuel_type TEXT DEFAULT 'diesel',
  payment_method TEXT,
  card_last_four TEXT,
  receipt_url TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_fuel_org ON fuel_transactions(organization_id);
CREATE INDEX idx_fuel_date ON fuel_transactions(organization_id, date);

-- ============================================
-- MAINTENANCE RECORDS
-- ============================================
CREATE TABLE maintenance_records (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  truck_id UUID REFERENCES trucks(id),
  service_type TEXT NOT NULL,
  description TEXT,
  date DATE NOT NULL,
  mileage INTEGER,
  vendor TEXT,
  cost DECIMAL(10,2),
  parts_cost DECIMAL(10,2),
  labor_cost DECIMAL(10,2),
  next_service_date DATE,
  next_service_mileage INTEGER,
  receipt_url TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_maintenance_org ON maintenance_records(organization_id);

-- ============================================
-- FIXED COSTS (monthly recurring)
-- ============================================
CREATE TABLE fixed_costs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  truck_id UUID REFERENCES trucks(id),
  category TEXT NOT NULL,
  description TEXT,
  amount DECIMAL(10,2) NOT NULL,
  frequency TEXT DEFAULT 'monthly' CHECK (frequency IN ('weekly', 'monthly', 'quarterly', 'annual')),
  start_date DATE,
  end_date DATE,
  vendor TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_fixed_costs_org ON fixed_costs(organization_id);

-- ============================================
-- VARIABLE COSTS
-- ============================================
CREATE TABLE variable_costs (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  trip_id UUID REFERENCES trips(id),
  truck_id UUID REFERENCES trucks(id),
  driver_id UUID REFERENCES drivers(id),
  category TEXT NOT NULL,
  description TEXT,
  amount DECIMAL(10,2) NOT NULL,
  date DATE NOT NULL,
  vendor TEXT,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_variable_costs_org ON variable_costs(organization_id);

-- ============================================
-- TICKETS (traffic violations)
-- ============================================
CREATE TABLE tickets (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  driver_id UUID REFERENCES drivers(id),
  truck_id UUID REFERENCES trucks(id),
  date DATE NOT NULL,
  location TEXT,
  state TEXT,
  violation_type TEXT,
  description TEXT,
  fine_amount DECIMAL(10,2),
  points INTEGER,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'contested', 'dismissed')),
  due_date DATE,
  paid_date DATE,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_tickets_org ON tickets(organization_id);

-- ============================================
-- VIOLATIONS (safety/DOT)
-- ============================================
CREATE TABLE violations (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  driver_id UUID REFERENCES drivers(id),
  truck_id UUID REFERENCES trucks(id),
  inspection_id TEXT,
  date DATE NOT NULL,
  location TEXT,
  state TEXT,
  violation_code TEXT,
  description TEXT,
  severity TEXT CHECK (severity IN ('warning', 'minor', 'major', 'oos')),
  out_of_service BOOLEAN DEFAULT false,
  corrected BOOLEAN DEFAULT false,
  corrected_date DATE,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_violations_org ON violations(organization_id);

-- ============================================
-- ACCIDENTS
-- ============================================
CREATE TABLE accidents (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  driver_id UUID REFERENCES drivers(id),
  truck_id UUID REFERENCES trucks(id),
  trip_id UUID REFERENCES trips(id),
  date DATE NOT NULL,
  time TIME,
  location TEXT,
  city TEXT,
  state TEXT,
  description TEXT,
  police_report_number TEXT,
  injuries BOOLEAN DEFAULT false,
  fatalities BOOLEAN DEFAULT false,
  tow_required BOOLEAN DEFAULT false,
  driver_fault BOOLEAN,
  estimated_damage DECIMAL(12,2),
  insurance_claim_number TEXT,
  status TEXT DEFAULT 'open' CHECK (status IN ('open', 'under_review', 'closed')),
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_accidents_org ON accidents(organization_id);

-- ============================================
-- CLAIMS (insurance)
-- ============================================
CREATE TABLE claims (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  accident_id UUID REFERENCES accidents(id),
  trip_id UUID REFERENCES trips(id),
  claim_type TEXT CHECK (claim_type IN ('cargo', 'liability', 'collision', 'comprehensive', 'workers_comp')),
  claim_number TEXT,
  date_filed DATE,
  insurance_company TEXT,
  adjuster_name TEXT,
  adjuster_phone TEXT,
  adjuster_email TEXT,
  amount_claimed DECIMAL(12,2),
  amount_paid DECIMAL(12,2),
  deductible DECIMAL(10,2),
  status TEXT DEFAULT 'open' CHECK (status IN ('open', 'pending', 'approved', 'denied', 'closed')),
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_claims_org ON claims(organization_id);

-- ============================================
-- DRIVER FILES (documents)
-- ============================================
CREATE TABLE driver_files (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  driver_id UUID NOT NULL REFERENCES drivers(id) ON DELETE CASCADE,
  file_name TEXT NOT NULL,
  file_type TEXT,
  file_url TEXT NOT NULL,
  category TEXT,
  expiration_date DATE,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_driver_files_org ON driver_files(organization_id);
CREATE INDEX idx_driver_files_driver ON driver_files(driver_id);

-- ============================================
-- TRUCK FILES (documents)
-- ============================================
CREATE TABLE truck_files (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  truck_id UUID NOT NULL REFERENCES trucks(id) ON DELETE CASCADE,
  file_name TEXT NOT NULL,
  file_type TEXT,
  file_url TEXT NOT NULL,
  category TEXT,
  expiration_date DATE,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_truck_files_org ON truck_files(organization_id);
CREATE INDEX idx_truck_files_truck ON truck_files(truck_id);

-- ============================================
-- TICKET FILES
-- ============================================
CREATE TABLE ticket_files (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  ticket_id UUID NOT NULL REFERENCES tickets(id) ON DELETE CASCADE,
  file_name TEXT NOT NULL,
  file_type TEXT,
  file_url TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_ticket_files_org ON ticket_files(organization_id);

-- ============================================
-- VIOLATION FILES
-- ============================================
CREATE TABLE violation_files (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  violation_id UUID NOT NULL REFERENCES violations(id) ON DELETE CASCADE,
  file_name TEXT NOT NULL,
  file_type TEXT,
  file_url TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_violation_files_org ON violation_files(organization_id);

-- ============================================
-- CLAIM FILES
-- ============================================
CREATE TABLE claim_files (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  claim_id UUID NOT NULL REFERENCES claims(id) ON DELETE CASCADE,
  file_name TEXT NOT NULL,
  file_type TEXT,
  file_url TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_claim_files_org ON claim_files(organization_id);

-- ============================================
-- TASKS
-- ============================================
CREATE TABLE tasks (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  assigned_to UUID REFERENCES users(id),
  created_by UUID REFERENCES users(id),
  title TEXT NOT NULL,
  description TEXT,
  due_date DATE,
  priority TEXT DEFAULT 'medium' CHECK (priority IN ('low', 'medium', 'high', 'urgent')),
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'in_progress', 'completed', 'cancelled')),
  related_type TEXT,
  related_id UUID,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_tasks_org ON tasks(organization_id);
CREATE INDEX idx_tasks_assigned ON tasks(assigned_to);

-- ============================================
-- CHAT MESSAGES
-- ============================================
CREATE TABLE chat_messages (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id),
  channel TEXT DEFAULT 'general',
  message TEXT NOT NULL,
  attachments JSONB DEFAULT '[]',
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_chat_org ON chat_messages(organization_id);
CREATE INDEX idx_chat_channel ON chat_messages(organization_id, channel);

-- ============================================
-- ACTIVITY LOG (audit trail)
-- ============================================
CREATE TABLE activity_log (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,
  user_id UUID REFERENCES users(id),
  action TEXT NOT NULL,
  entity_type TEXT,
  entity_id UUID,
  details JSONB DEFAULT '{}',
  ip_address TEXT,
  user_agent TEXT,
  created_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_activity_org ON activity_log(organization_id);
CREATE INDEX idx_activity_user ON activity_log(user_id);
CREATE INDEX idx_activity_entity ON activity_log(entity_type, entity_id);

-- ============================================
-- COMPLIANCE TASKS
-- ============================================
CREATE TABLE compliance_tasks (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  driver_id UUID REFERENCES drivers(id),
  truck_id UUID REFERENCES trucks(id),
  task_type TEXT NOT NULL,
  description TEXT,
  due_date DATE NOT NULL,
  completed_date DATE,
  status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'overdue', 'waived')),
  reminder_sent BOOLEAN DEFAULT false,
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_compliance_org ON compliance_tasks(organization_id);
CREATE INDEX idx_compliance_due ON compliance_tasks(organization_id, due_date);

-- ============================================
-- DRIVER APPLICATIONS (public, no org_id initially)
-- ============================================
CREATE TABLE driver_applications (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID REFERENCES organizations(id),
  application_code TEXT UNIQUE DEFAULT encode(gen_random_bytes(8), 'hex'),
  status TEXT DEFAULT 'submitted' CHECK (status IN ('submitted', 'under_review', 'approved', 'rejected', 'withdrawn')),
  -- Personal Info
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL,
  email TEXT NOT NULL,
  phone TEXT NOT NULL,
  date_of_birth DATE,
  ssn_last_four TEXT,
  -- Address
  address TEXT,
  city TEXT,
  state TEXT,
  zip TEXT,
  -- CDL Info
  cdl_number TEXT,
  cdl_state TEXT,
  cdl_class TEXT,
  cdl_expiration DATE,
  endorsements TEXT[],
  -- Experience
  years_experience INTEGER,
  equipment_experience TEXT[],
  accidents_last_3_years INTEGER DEFAULT 0,
  violations_last_3_years INTEGER DEFAULT 0,
  -- Employment History (JSON array)
  employment_history JSONB DEFAULT '[]',
  -- Consent
  background_check_consent BOOLEAN DEFAULT false,
  drug_test_consent BOOLEAN DEFAULT false,
  mvr_consent BOOLEAN DEFAULT false,
  -- Meta
  referral_source TEXT,
  notes TEXT,
  reviewed_by UUID REFERENCES users(id),
  reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_applications_org ON driver_applications(organization_id);
CREATE INDEX idx_applications_code ON driver_applications(application_code);

-- ============================================
-- LOCAL DRIVERS (temp/local hauling)
-- ============================================
CREATE TABLE local_drivers (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  phone TEXT,
  email TEXT,
  license_number TEXT,
  license_state TEXT,
  license_expiration DATE,
  status TEXT DEFAULT 'active',
  notes TEXT,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

CREATE INDEX idx_local_drivers_org ON local_drivers(organization_id);

-- ============================================
-- UPDATED_AT TRIGGER FUNCTION
-- ============================================
CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Apply trigger to all tables with updated_at
DO $$
DECLARE
  t TEXT;
BEGIN
  FOR t IN
    SELECT table_name
    FROM information_schema.columns
    WHERE column_name = 'updated_at'
    AND table_schema = 'public'
  LOOP
    EXECUTE format('
      DROP TRIGGER IF EXISTS update_%I_updated_at ON %I;
      CREATE TRIGGER update_%I_updated_at
      BEFORE UPDATE ON %I
      FOR EACH ROW
      EXECUTE FUNCTION update_updated_at();
    ', t, t, t, t);
  END LOOP;
END;
$$;
