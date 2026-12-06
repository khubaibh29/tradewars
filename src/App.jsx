import { useEffect, useState } from 'react';
import { supabase } from './supabase';
import Login from './Login.jsx';
import Dashboard from './Dashboard.jsx';
import Admin from './Admin.jsx';

export default function App() {
  const [session, setSession] = useState(undefined);
  const [role, setRole] = useState(null);

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => setSession(data.session));
    const { data: sub } = supabase.auth.onAuthStateChange((_e, s) => setSession(s));
    return () => sub.subscription.unsubscribe();
  }, []);

  useEffect(() => {
    if (!session) { setRole(null); return; }
    supabase.rpc('my_role').then(({ data }) => setRole(data || 'none'));
  }, [session?.user?.id]);

  const logout = () => supabase.auth.signOut();

  if (session === undefined) return <div className="center">Loading…</div>;
  if (!session) return <Login />;
  if (!role) return <div className="center">Loading…</div>;
  if (role === 'admin') return <Admin onLogout={logout} />;
  if (role === 'team') return <Dashboard onLogout={logout} />;
  return (
    <div className="center">
      <p>This account is not set up for Tradewars.</p>
      <button onClick={logout}>Log out</button>
    </div>
  );
}
