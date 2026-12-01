# Navoryn

Navoryn is a responsive, multi-user team workspace inspired by the visual reference you supplied: soft neutral canvas, vivid lime schedule strip, rounded white lead/task cards, and a dark summary panel.

## Stack

- React + Vite
- Supabase Auth, Postgres, Row Level Security and Realtime
- Netlify static hosting
- Centralized UI/UX files in `src/ui/`

## UI/UX editing

Start with `src/ui/theme.css`. It contains the global design tokens: colors, typography, spacing, radii and shadows. The rest of the visual system is split into:

- `src/ui/app.css` — component appearance
- `src/ui/responsive.css` — tablet/mobile behavior

Application logic is kept in `src/App.jsx` and the Supabase client in `src/lib/supabase.js`. A theme change should not require editing application logic.

## Run locally

1. Install Node.js (LTS).
2. Copy `.env.example` to `.env`.
3. Add your Supabase project URL and publishable/anon key.
4. In the project folder run:

```bash
npm install
npm run dev
```

Without Supabase credentials, you can open the demo workspace. Demo mode is for preview only; its changes are not shared or saved to a server.

## Configure Supabase

1. Create a Supabase project.
2. Open **SQL Editor** in the Supabase dashboard.
3. Run the complete contents of `supabase/schema.sql`.
4. In **Project Settings → API**, copy the Project URL and publishable key (or legacy anon key).
5. Put them in `.env`:

```env
VITE_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
VITE_SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY
```

6. In **Authentication → URL Configuration**, add your local URL and the deployed Netlify URL to the allowed redirect URLs.
7. In **Database → Replication**, verify `leads` and `tasks` are enabled for Realtime if your project does not automatically apply the publication entries in the SQL script.

The app creates a starter workspace and membership after a user's first sign-in. For a second person to collaborate, add an invitation flow and insert that person's `auth.users` ID into `workspace_members` for the same workspace. The schema protects workspace data with RLS. Do not expose a Supabase service-role or secret key in the browser.

## Publish free with GitHub + Netlify

1. Create a new GitHub repository named `navoryn`.
2. Upload/push the contents of this folder to the repository root (not the containing parent folder).
3. In Netlify choose **Add new site → Import an existing project** and connect the GitHub repository.
4. Build command: `npm run build`; publish directory: `dist`. `netlify.toml` already contains these values.
5. In Netlify **Site configuration → Environment variables**, add:
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_ANON_KEY`
6. Trigger a new deploy.

Netlify's free tier and Supabase's free tier have usage limits and terms that can change. A custom domain is optional and may cost money.

## Current implementation scope

Included: sign-up/sign-in, first-workspace bootstrap, shared workspace membership foundation, lead/task reads, task creation, responsive dashboard and Realtime subscriptions.

Not yet included: invitation UI/email delivery, lead create/edit/delete UI, task edit/delete and assignment workflow, file storage, calendar provider integration, advanced reporting, role-management UI and automated tests. Add these before treating Navoryn as a production-ready business-critical system.
