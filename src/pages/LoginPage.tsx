import React, { useState } from 'react';
import { Navigate, useNavigate, useParams } from 'react-router-dom';
import { ROLE_META, ROLE_SLUGS, useAuth } from '../context/AuthContext';
import { BrandHeader, DarkScreen, GlassCard, YellowButton } from '../components/ui';

export const LoginPage: React.FC = () => {
  const { slug = '' } = useParams();
  const navigate = useNavigate();
  const { login } = useAuth();
  const [id, setId] = useState('');
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [showAdminHelp, setShowAdminHelp] = useState(false);

  const role = ROLE_SLUGS[slug];
  if (!role) return <Navigate to="/roles" replace />;
  const meta = ROLE_META[role];

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setError('');
    const result = await login(role, id);
    setBusy(false);
    if (result.success) navigate(meta.home, { replace: true });
    else setError(result.error || 'Sign in failed.');
  };

  return (
    <DarkScreen className="flex flex-col">
      <BrandHeader title="Log In" onBack={() => navigate('/roles')} />

      <form onSubmit={submit} className="mt-6 px-[2px]">
        <GlassCard radius={44} className="!p-4">
          <label className="block">
            <span className="mb-2 block text-[16px] text-white">{meta.idLabel}</span>
            <input
              className="h-[46px] w-full rounded-[15px] bg-white px-3 text-[16px] text-[#1a2a30] outline-none focus:ring-2 focus:ring-[#f7c863]"
              value={id}
              onChange={(e) => setId(e.target.value)}
              autoFocus
              autoCapitalize="characters"
              autoComplete="off"
            />
          </label>
          <YellowButton type="submit" disabled={busy || !id.trim()} className="mt-4">
            {busy ? 'Checking…' : 'Continue'}
          </YellowButton>
          {error && <p className="mt-3 text-center text-[14px] text-[#ffd9d9]">{error}</p>}
        </GlassCard>
      </form>

      <img src="/assets/login-illustration.svg" alt="" className="mt-6 w-full" />

      <p className="mt-auto pb-6 text-center text-[16px] text-black/70">
        Don’t have an account?{' '}
        <button type="button" className="font-bold text-black" onClick={() => setShowAdminHelp((v) => !v)}>
          Contact Admin
        </button>
      </p>
      {showAdminHelp && (
        <p className="-mt-3 pb-4 text-center text-[13px] text-black/80">
          IDs are issued by your Mine Manager or Safety Officer.
        </p>
      )}
    </DarkScreen>
  );
};
