# VroomX TMS - Multi-Tenant Transportation Management System

A production-ready, multi-tenant SaaS platform for fleet and transportation management.

## Features

- Fleet Management (trucks, trailers, maintenance)
- Driver Management (profiles, compliance, payroll)
- Trip & Dispatch Management
- Financial Tracking (expenses, revenue, P&L)
- FMCSA Compliance Tools
- Real-time GPS Tracking
- Team Chat & Collaboration
- Analytics & Reporting

## Tech Stack

- **Frontend**: Vanilla HTML/CSS/JavaScript (PWA)
- **Backend**: Supabase (PostgreSQL + Auth + Edge Functions)
- **Hosting**: Netlify
- **Email**: Resend

## Setup

### 1. Create Supabase Project

1. Go to [supabase.com](https://supabase.com) and create a new project
2. Run the migrations in `supabase/migrations/` in order
3. Copy your project URL and anon key

### 2. Deploy to Netlify

1. Push this repo to GitHub
2. Connect to Netlify
3. Add environment variables in Netlify dashboard:
   - `SUPABASE_URL`
   - `SUPABASE_ANON_KEY`

### 3. Configure Email (Optional)

1. Create account at [resend.com](https://resend.com)
2. Add `RESEND_API_KEY` to Supabase Edge Function secrets

## Multi-Tenancy

Each organization (tenant) has complete data isolation:
- All tables include `organization_id` column
- Row Level Security (RLS) ensures users only see their organization's data
- Admins can invite team members to their organization

## License

Proprietary - All rights reserved.
