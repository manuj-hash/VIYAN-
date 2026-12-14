# Viyan

Viyan is an opportunity discovery and intelligence platform. It helps people discover relevant schemes, services, benefits and other opportunities, understand eligibility, and follow important changes with clear evidence and status information.

## Project status

The repository contains a working-in-progress React web application with public opportunity discovery, Supabase authentication, saved and tracked opportunities, beneficiary profiles, structured eligibility estimates, notifications UI, and an admin review workspace. Collection and document-processing workers are under development in separate pull requests. A production-ready, continuously populated nationwide catalogue has not yet been demonstrated.

## Repository structure

```text
apps/
  web/                 React + TypeScript + Vite citizen-facing application
workers/               Official-source collection, extraction and classification workers (in development)
supabase/              Database schema, RLS policies and migrations
```

## Requirements

- Node.js 22.12 or newer
- npm

## Run locally

From the repository root:

```bash
npm install
```

Copy `apps/web/.env.example` to `apps/web/.env.local`. Confirm the Supabase project URL and publishable key match the intended Viyan project. The example contains only a browser-safe publishable key; never add a service-role or secret key.

Start the web app:

```bash
npm run dev
```

Create a production build locally:

```bash
npm run build
```

Run TypeScript checks:

```bash
npm run typecheck
```

## Environment and security

- Only the Supabase project URL and publishable key belong in the browser application.
- Never put a Supabase service-role key, secret key, database password, or other privileged credential in frontend code or committed files.
- All exposed database tables must have deliberate grants and Row Level Security policies.
- A configured environment variable does not prove that a live database connection or authorization policy is working.
- Public Explore displays only records marked published and excludes preview/demo records. An empty catalogue means no verified records are currently available; do not fill it with invented opportunities.

## Product integrity

- Public discovery should not require registration.
- Personalization is optional and should request only information relevant to the selected category.
- Eligibility results are informational estimates, not official approval.
- Opportunity information must retain source evidence, verification status and change history.
- Sample data must be clearly distinguished from verified live information.

## Deployment

Deployment is intentionally not configured as an automatic action in this development phase. Do not deploy or publish without the project owner's explicit approval.
