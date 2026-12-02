import { createClient } from '@supabase/supabase-js'

// Navoryn's production Supabase project. These are browser-safe public values:
// never place a service-role or secret key in this file.
const url = 'https://xadobjuvycrpwjxbsfee.supabase.co'
const key = 'sb_publishable_zTWCYwGe86Jbx8bPC_fQeA_Lc62GIHE'

export const isSupabaseConfigured = Boolean(url && key)

export const supabase = createClient(url, key, {
  auth: {
    persistSession: true,
    autoRefreshToken: true,
    detectSessionInUrl: true,
    flowType: 'pkce',
  },
  realtime: { params: { eventsPerSecond: 10 } },
})
