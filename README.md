# Viyan

Viyan is an opportunity discovery and intelligence platform. It helps people discover relevant schemes, services, benefits and other opportunities, understand eligibility, and follow important changes with clear evidence and status information.

## Project status

The repository currently contains the initial web application foundation. It is not a production application and does not yet contain live opportunity data, authentication flows, eligibility calculations, or source-monitoring workers.

## Repository structure

```text
apps/
  web/                 React + TypeScript + Vite citizen-facing application
supabase/              Database project configuration and migrations (being established)
```

## Requirements

- Node.js 22.12 or newer
- npm

## Run locally

From the repository root:

```bash
npm install
```

Copy `apps/web/.env.example` to `apps/web/.env.local`, then fill in the Supabase project URL and publishable key from the Supabase dashboard.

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

## Product integrity

- Public discovery should not require registration.
- Personalization is optional and should request only information relevant to the selected category.
- Eligibility results are informational estimates, not official approval.
- Opportunity information must retain source evidence, verification status and change history.
- Sample data must be clearly distinguished from verified live information.

## Deployment

Deployment is intentionally not configured as an automatic action in this development phase. Do not deploy or publish without the project owner's explicit approval.
