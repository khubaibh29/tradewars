import { useState } from 'react';
import { supabase, emailFor } from './supabase';
import { Logo } from './ui';

export default function Login() {
  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);

  async function submit(e) {
    e.preventDefault();
    setBusy(true); setError('');
    if (import.meta.env.VITE_DEMO) supabase.setDemoName(username.trim());
    const { error } = await supabase.auth.signInWithPassword({ email: emailFor(username), password });
    setBusy(false);
    if (error) setError('Wrong username or password.');
  }

  return (
    <div className="center">
      <div className="hero-logo">
        <Logo size={56} />
        <h1 className="logo">TRADE<span>WARS</span></h1>
        <p className="tag-line">Flare virtual investing competition</p>
      </div>
      <form className="card login" onSubmit={submit}>
        <label>Name
          <input value={username} onChange={(e) => setUsername(e.target.value)}
                 autoCapitalize="none" autoCorrect="off" autoFocus placeholder="Your team name" />
        </label>
        <label>Password
          <input type="password" value={password} onChange={(e) => setPassword(e.target.value)} />
        </label>
        {import.meta.env.VITE_DEMO && (
          <div className="toast ok">Preview mode: type any team name, or <b>admin</b>, with any password.</div>
        )}
        {error && <div className="toast err">{error}</div>}
        <button className="btn gold" disabled={busy || !username || !password}>
          {busy ? 'Logging in…' : 'Log in'}
        </button>
      </form>
    </div>
  );
}
