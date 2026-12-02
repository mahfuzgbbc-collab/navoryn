import { createClient } from '@supabase/supabase-js'

// These are public browser credentials for the Navoryn Supabase project.
// Environment variables can override them, but production does not depend on
// Netlify having been configured manually.
const url = (import.meta.env.VITE_SUPABASE_URL || 'https://xadobjuvycrpwjxbsfee.supabase.co').trim()
const key = (
  import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY ||
  import.meta.env.VITE_SUPABASE_ANON_KEY ||
  'sb_publishable_zTWCYwGe86Jbx8bPC_fQeA_Lc62GIHE'
).trim()

export const isSupabaseConfigured = Boolean(
  url && key && /^https:\/\/[a-z0-9-]+\.supabase\.co$/i.test(url)
)

export const supabase = isSupabaseConfigured
  ? createClient(url, key, {
      auth: {
        persistSession: true,
        autoRefreshToken: true,
        detectSessionInUrl: true,
        flowType: 'pkce',
      },
      realtime: { params: { eventsPerSecond: 10 } },
    })
  : null
