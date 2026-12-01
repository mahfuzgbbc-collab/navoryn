import { useEffect, useMemo, useState } from 'react'
import { Activity, Bell, CalendarDays, Check, ChevronDown, CircleHelp, FileText, Filter, LayoutDashboard, LogOut, Menu, MoreHorizontal, Plus, Search, Settings, Sparkles, Target, Users, Video, X } from 'lucide-react'
import { isSupabaseConfigured, supabase } from './lib/supabase'

const demoLeads = [
  { id: 'd1', name: 'Jane Doe', role: 'Marketing Director', company: 'Matchbox', stage: 'New lead', interest: 'High client', initials: 'JD', tone: '#e8c2a7' },
  { id: 'd2', name: 'Darlene Robertson', role: 'Financial Manager', company: 'Ford', stage: 'Contacted', interest: 'Great interest', initials: 'DR', tone: '#d8b18f' },
  { id: 'd3', name: 'Wade Warren', role: 'Operations Manager', company: 'Zenith', stage: 'Qualified', interest: 'Medium interest', initials: 'WW', tone: '#d9c4ad' },
  { id: 'd4', name: 'Jonah Jude', role: 'Web Developer', company: 'Blue Coast', stage: 'Proposal', interest: 'Low interest', initials: 'JJ', tone: '#c8d2c1' },
]
const demoTasks = [
  { id: 't1', title: 'Google Meet Call', owner: 'Peter Thomas', role: 'Sales manager', time: 'Today · 2:00 pm', status: 'Call scheduled', featured: true, initials: 'PT', icon: 'video' },
  { id: 't2', title: 'Send Proposal', owner: 'Aubrey Reynolds', role: 'Client success', time: 'Today · 3:30 pm', status: 'Waiting proposal', initials: 'AR', icon: 'file' },
  { id: 't3', title: 'Google Meet Call', owner: 'Miriam Foster', role: 'Project manager', time: 'Today · 4:00 pm', status: 'Call scheduled', initials: 'MF', icon: 'video' },
]
const initials = (name = 'You') => name.split(/[\\s@._-]/).filter(Boolean).slice(0,2).map(s=>s[0].toUpperCase()).join('')
const today = new Intl.DateTimeFormat('en', { weekday: 'long', day: 'numeric', month: 'long' }).format(new Date())

function Auth({ onDemo }) {
  const [mode, setMode] = useState('signin')
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [name, setName] = useState('')
  const [busy, setBusy] = useState(false)
  const [message, setMessage] = useState('')
  async function submit(e) {
    e.preventDefault()
    if (!supabase) { onDemo(); return }
    setBusy(true); setMessage('')
    try {
      if (mode === 'signup') {
        const { error } = await supabase.auth.signUp({ email, password, options: { data: { full_name: name } } })
        if (error) throw error
        setMessage('Account created. Check your email to confirm your address, then sign in.')
        setMode('signin')
      } else {
        const { error } = await supabase.auth.signInWithPassword({ email, password })
        if (error) throw error
      }
    } catch (err) { setMessage(err.message || 'Authentication failed.') }
    finally { setBusy(false) }
  }
  return <div className="auth-screen"><form className="auth-card" onSubmit={submit}>
    <div className="brand-mark">N.</div><h1>Welcome to Navoryn</h1><p>Your team's workspace for leads, deals and daily execution.</p>
    {mode === 'signup' && <div className="field"><label>YOUR NAME</label><input value={name} onChange={e=>setName(e.target.value)} placeholder="Your name" required /></div>}
    <div className="field"><label>EMAIL ADDRESS</label><input type="email" value={email} onChange={e=>setEmail(e.target.value)} placeholder="you@company.com" required /></div>
    <div className="field"><label>PASSWORD</label><input type="password" minLength="6" value={password} onChange={e=>setPassword(e.target.value)} placeholder="At least 6 characters" required /></div>
    {message && <div className="notice">{message}</div>}
    <button className="primary-button" disabled={busy}>{busy ? 'Please wait…' : mode === 'signup' ? 'Create account' : 'Sign in'}</button>
    <button type="button" className="muted-button" onClick={()=>{setMode(mode==='signup'?'signin':'signup');setMessage('')}}>{mode==='signup'?'Already have an account? Sign in':'New to Navoryn? Create an account'}</button>
    {!isSupabaseConfigured && <><div className="demo-note">Supabase is not configured yet. You can preview the complete interface in demo mode. Add your Supabase environment variables to enable real accounts and shared data.</div><button type="button" className="soft-button" style={{width:'100%',marginTop:10}} onClick={onDemo}>Explore demo workspace</button></>}
  </form></div>
}

function Modal({ onClose, onSave }) {
  const [title, setTitle] = useState('')
  const [person, setPerson] = useState('')
  return <div className="modal-backdrop" onMouseDown={e=>e.target===e.currentTarget&&onClose()}><form className="modal-card" onSubmit={e=>{e.preventDefault();onSave({title,person});onClose()}}>
    <div style={{display:'flex',justifyContent:'space-between',alignItems:'center'}}><h2>Create a task</h2><button type="button" className="icon-button" onClick={onClose}><X size={16}/></button></div>
    <div className="field"><label>TASK TITLE</label><input autoFocus value={title} onChange={e=>setTitle(e.target.value)} placeholder="What needs to happen?" required /></div>
    <div className="field"><label>ASSIGNEE</label><input value={person} onChange={e=>setPerson(e.target.value)} placeholder="Team member (optional)" /></div>
    <div className="modal-actions"><button type="button" className="soft-button" onClick={onClose}>Cancel</button><button className="primary-button">Create task</button></div>
  </form></div>
}

export default function App() {
  const [session, setSession] = useState(null)
  const [demo, setDemo] = useState(!isSupabaseConfigured)
  const [leads, setLeads] = useState(demoLeads)
  const [tasks, setTasks] = useState(demoTasks)
  const [workspace, setWorkspace] = useState('My Workspace')
  const [profileName, setProfileName] = useState('Mahfuz')
  const [modal, setModal] = useState(false)
  const [filter, setFilter] = useState('All')
  const [toast, setToast] = useState('')
  const [loading, setLoading] = useState(isSupabaseConfigured)
  const [view, setView] = useState('workspace')

  useEffect(() => {
    if (!supabase) { setLoading(false); return }
    supabase.auth.getSession().then(({ data }) => setSession(data.session))
    const { data: listener } = supabase.auth.onAuthStateChange((_event, next) => setSession(next))
    return () => listener.subscription.unsubscribe()
  }, [])

  useEffect(() => {
    if (!session?.user || !supabase) return
    let alive = true
    let realtimeChannel = null
    async function load() {
      setLoading(true)
      const user = session.user
      setProfileName(user.user_metadata?.full_name || user.email?.split('@')[0] || 'Teammate')
      let { data: memberships, error: memberError } = await supabase.from('workspace_members').select('workspace_id, role, workspaces(id,name)').eq('user_id', user.id).limit(1)
      if (memberError) { setToast('Run the Supabase setup SQL from the project folder.'); setLoading(false); return }
      let ws = memberships?.[0]?.workspaces
      if (!ws) {
        const { data: created, error } = await supabase.from('workspaces').insert({ name: 'My Workspace', owner_id: user.id }).select().single()
        if (error) { setToast(error.message); setLoading(false); return }
        const { error: joinError } = await supabase.from('workspace_members').insert({ workspace_id: created.id, user_id: user.id, role: 'owner' })
        if (joinError) { setToast(joinError.message); setLoading(false); return }
        ws = created
      }
      if (!alive) return
      setWorkspace(ws.name)
      await loadRows(ws.id)
      realtimeChannel = supabase.channel(`workspace-${ws.id}`)
        .on('postgres_changes', { event:'*', schema:'public', table:'leads', filter:`workspace_id=eq.${ws.id}` }, () => loadRows(ws.id))
        .on('postgres_changes', { event:'*', schema:'public', table:'tasks', filter:`workspace_id=eq.${ws.id}` }, () => loadRows(ws.id))
        .subscribe()
      setLoading(false)
    }
    async function loadRows(workspaceId) {
      const [{ data: leadRows }, { data: taskRows }] = await Promise.all([
        supabase.from('leads').select('*').eq('workspace_id', workspaceId).order('created_at', { ascending: false }),
        supabase.from('tasks').select('*').eq('workspace_id', workspaceId).order('created_at', { ascending: false })
      ])
      if (!alive) return
      setLeads(leadRows?.length ? leadRows.map(x=>({...x, initials:initials(x.name), role:x.role||'Lead', company:x.company||'', stage:x.stage||'New lead', interest:x.interest||'New'})) : [])
      setTasks(taskRows?.length ? taskRows.map(x=>({...x, owner:x.assignee_name||'Unassigned', role:'Team task', time:x.due_at ? new Date(x.due_at).toLocaleString() : 'No due date', status:x.status||'To do', initials:initials(x.assignee_name||'U'), featured:false})) : [])
    }
    load()
    return () => { alive = false; if (realtimeChannel) supabase.removeChannel(realtimeChannel) }
  }, [session])

  async function createTask({ title, person }) {
    if (session?.user && supabase) {
      const { data: membership } = await supabase.from('workspace_members').select('workspace_id').eq('user_id',session.user.id).limit(1).single()
      if (!membership) return setToast('No workspace membership found.')
      const { error } = await supabase.from('tasks').insert({ workspace_id:membership.workspace_id, title, assignee_name:person||null, status:'To do' })
      if (error) return setToast(error.message)
      setToast('Task added to your workspace.')
    } else {
      setTasks(prev=>[{id:crypto.randomUUID(),title,owner:person||'You',role:'Team task',time:'Just added',status:'To do',initials:initials(person||'You')},...prev])
      setToast('Demo task added.')
    }
  }
  async function signOut() {
    if (supabase) await supabase.auth.signOut()
    setSession(null); setDemo(false); setLeads(demoLeads); setTasks(demoTasks)
  }
  if (!session && !demo) return <Auth onDemo={()=>setDemo(true)} />
  const visibleLeads = leads.filter(l => filter==='All' || (filter==='High client' ? String(l.interest).toLowerCase().includes('high') : String(l.stage).toLowerCase()===filter.toLowerCase()))
  return <div className="app-shell">
    <header className="topbar">
      <div className="brand-mark">N.</div>
      <div className="schedule-track"><span className="schedule-label">Your Schedule</span><span className="schedule-date"><CalendarDays size={12} style={{verticalAlign:'middle',marginRight:4}}/>{today}</span><div className="schedule-lime"><span>●</span><span>10:00 am</span><span className="avatar">PT</span><span>2:00 pm</span><span className="avatar">AR</span></div></div>
      <div className="top-actions"><button className="icon-button" aria-label="Notifications"><Bell size={16}/></button><div className="avatar dark">{initials(profileName)}</div></div>
    </header>
    <div className="workspace">
      <nav className="rail" aria-label="Main navigation">
        <button className={`rail-button ${view==='workspace'?'active':''}`} title="Workspace" onClick={()=>setView('workspace')}><LayoutDashboard size={17}/></button>
        <button className={`rail-button ${view==='leads'?'active':''}`} title="Leads" onClick={()=>setView('leads')}><Users size={17}/></button>
        <button className={`rail-button ${view==='tasks'?'active':''}`} title="Tasks" onClick={()=>setView('tasks')}><Check size={17}/></button>
        <button className="rail-button" title="Settings" onClick={()=>setToast('Workspace settings are coming next.')}><Settings size={17}/></button>
        <div className="rail-spacer"/>
        <button className="rail-button" title="Help" onClick={()=>setToast('Welcome to Navoryn.')}><CircleHelp size={17}/></button>
        {session && <button className="rail-button" title="Sign out" onClick={signOut}><LogOut size={17}/></button>}
      </nav>
      <main className="main-content">
        <div className="page-heading">
          <h1>{view==='workspace'?'WORKSPACE':view==='leads'?'LEADS':'YOUR TASKS'}</h1>
          <button className="primary-button" onClick={()=>setModal(true)}><Plus size={14}/> New Task</button>
          <div className="metric-row">
            <div className="metric"><strong>{leads.length}</strong><span>Deals</span><small>↗ 12%</small></div>
            <div className="metric"><strong>{tasks.filter(t=>t.status==='Won'||t.status==='Completed').length || 20}</strong><span>Won</span><small>↗ 8%</small></div>
            <div className="metric"><strong>3</strong><span>Lost</span><small>↘ 2%</small></div>
          </div>
        </div>
        {loading && <div className="notice">Connecting to your shared workspace…</div>}
        <div className="content-layout">
          <div>
            {(view==='workspace'||view==='leads') && <section className="section-block">
              <div className="section-head"><h2>New Leads</h2><span className="section-count">{leads.length} Leads</span><div className="filters">
                {['All','High client','Qualified','Proposal'].map(x=><button key={x} className={`filter-chip ${filter===x?'active':''}`} onClick={()=>setFilter(x)}>{x}</button>)}
                <button className="filter-chip" onClick={()=>setToast('Search is ready to connect to your lead list.')}><Search size={13}/></button>
              </div></div>
              <div className="lead-grid">{visibleLeads.length ? visibleLeads.map((lead,i)=><article className="lead-card" key={lead.id}>
                <div className="lead-top"><div className="avatar" style={{background:lead.tone||'#d9ddd4'}}>{lead.initials||initials(lead.name)}</div><button className="muted-button" onClick={()=>setToast(`${lead.name} · ${lead.company||'Lead'}`)}><MoreHorizontal size={16}/></button></div>
                <h3>{lead.name}</h3><div className="lead-role">{lead.role}</div><div className="lead-company">{lead.company}</div>
                <div className="lead-tags"><span className="tag">{lead.stage}</span><span className="tag">{lead.interest}</span><span className="priority-dots"><i/><i/><i/></span></div>
              </article>) : <div className="empty-state">No leads in this filter yet.</div>}</div>
            </section>}
            {(view==='workspace'||view==='tasks') && <section className="section-block">
              <div className="section-head"><h2>Your Day's Tasks</h2><span className="section-count">{tasks.length} Tasks</span><div className="filters"><button className="filter-chip active">All</button><button className="filter-chip">Due Today</button><button className="filter-chip">Overdue</button><button className="filter-chip">Completed</button></div></div>
              <div className="task-grid">{tasks.length ? tasks.slice(0,6).map((task,i)=><article className={`task-card ${task.featured?'featured':''}`} key={task.id}>
                <div className="task-card-top"><div className="task-owner"><div className="avatar">{task.initials||'TM'}</div><div><strong>{task.owner||'Team member'}</strong><span>{task.role||'Team task'}</span></div></div><button className="muted-button" onClick={()=>setToast(task.title)}><MoreHorizontal size={16}/></button></div>
                <div className="task-title">{task.icon==='file'?<FileText size={17}/>:<Video size={17}/>}<span>{task.title}</span></div><div className="task-meta">{task.time}</div>
                <div className="task-card-bottom"><span className="task-status">{task.status}</span><div className="avatar-stack"><div className="avatar">PT</div><div className="avatar">AR</div></div><button className="round-action" aria-label="Open task" onClick={()=>setToast(`Task: ${task.title}`)}><ChevronDown size={15}/></button></div>
              </article>) : <div className="empty-state">No tasks yet. Create your first task.</div>}</div>
            </section>}
          </div>
          <aside className="side-panel">
            <div className="panel-title"><span>Summary</span><button className="icon-button" style={{background:'#222522',color:'white'}} onClick={()=>setToast('Summary panel')}><MoreHorizontal size={16}/></button></div>
            <div className="panel-box"><div className="panel-label">Documents</div><div className="document-row"><div className="document-thumb"><FileText size={15}/><i/><i/><i/><i/></div><div className="document-thumb"><FileText size={15}/><i/><i/><i/><i/></div></div></div>
            <div className="panel-box"><div className="panel-label">Goal</div><div className="goal-number">72%</div><div className="goal-copy">Your team is moving toward its quarterly target. Keep your pipeline healthy and follow up with priority leads.</div><div className="progress-track"><span style={{width:'72%'}}/></div><div className="panel-label">Quarterly progress</div></div>
            <div className="panel-box"><div className="panel-label">Workspace</div><strong style={{fontSize:13}}>{workspace}</strong><div className="goal-copy" style={{marginTop:5}}>{session?'Shared team workspace · live sync':'Demo preview · connect Supabase for collaboration'}</div></div>
          </aside>
        </div>
      </main>
    </div>
    {modal && <Modal onClose={()=>setModal(false)} onSave={createTask}/>}
    {toast && <button className="toast" onClick={()=>setToast('')}>{toast} · dismiss</button>}
  </div>
}
