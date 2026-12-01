# Navoryn

Navoryn is a shared planning workspace for three business partners. Each business idea has a separate workspace with five sections: Goals, Notes & Plans, Actions, Today and Tomorrow.

## Stack
- React + Vite
- Supabase Auth, PostgreSQL, Row Level Security and Realtime
- Netlify static hosting
- GitHub source control

## UI/UX files
- `ui/theme.css` — global colors, typography, radii, spacing and design tokens.
- `ui/app.css` — component and layout styling.
- `ui/responsive.css` — tablet and mobile behavior.
- `App.jsx` — application features and interactions.

To change the platform's visual identity, start with `ui/app.css` and `ui/theme.css`. The app logic is separate.

## Run locally
```bash
npm install
cp .env.example .env
npm run dev
```
Add the Supabase URL and publishable/anon key to `.env`:
```env
VITE_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
VITE_SUPABASE_PUBLISHABLE_KEY=YOUR_SUPABASE_PUBLISHABLE_KEY
```
Never put a service-role or secret key in frontend environment variables.

## Supabase setup
1. Open the Supabase SQL Editor for your project.
2. Run the complete `schema.sql` file in the repository root.
3. Add `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` to Netlify environment variables. Do not add a service-role or `sb_secret_` key to Netlify's client build.
4. In Supabase Authentication → URL Configuration, add your Netlify site URL to the allowed redirect URLs.
5. In Supabase → Realtime → Settings, disable **Allow public access** so only authorized private channels can be joined. The schema adds member-scoped policies for private note broadcasts and presence. Enable Realtime for the planning tables if the SQL publication additions are not enabled automatically.

### Set up the three partners
1. Each of the three partners creates an account from the Navoryn sign-up page.
2. The first partner creates the first workspace.
3. From that workspace's sidebar, choose **Add partner** and enter each partner's registered email address.
4. Each workspace supports up to three partner accounts. Partners added to an existing workspace are copied into subsequently created workspaces.

The SQL function `add_workspace_partner` only lets an existing workspace member add another registered account. Row Level Security restricts workspace records to members.

## Publish on Netlify
- Build command: `npm run build`
- Publish directory: `dist`
- Add `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` in Netlify → Site configuration → Environment variables.
- Connect the GitHub repository and deploy.

## Current feature implementation
- Workspace creation, rename, archive and delete.
- Goals with descriptions, target dates and status.
- Notes list, pinning, search, rich-text formatting, autosave, comments and version snapshots.
- Actions with notes, assignees, due dates, status and linked goals.
- Today and Tomorrow lists, including one-click move to tomorrow.
- Supabase Auth, workspace membership, RLS and Realtime database subscriptions.
- Responsive desktop and mobile layouts.

## Collaboration notes
Notes currently use Supabase Realtime broadcast for shared live document updates and presence. This is a lightweight collaboration implementation, not a full CRDT editor; simultaneous edits to the same text range can overwrite one another. Remote cursor rendering, robust conflict-free merging, file uploads, and automatic email invitations are not yet implemented. Version snapshots are created when autosaves complete. Review and test these collaboration behaviors with all three accounts before relying on Navoryn for critical work.
