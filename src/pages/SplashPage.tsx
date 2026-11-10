import React, { useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { ROLE_META, useAuth } from '../context/AuthContext';

export const SplashPage: React.FC = () => {
  const navigate = useNavigate();
  const { user } = useAuth();

  const next = user ? ROLE_META[user.role].home : '/roles';

  useEffect(() => {
    const t = setTimeout(() => navigate(next, { replace: true }), 2200);
    return () => clearTimeout(t);
  }, [navigate, next]);

  return (
    <div
      className="mx-auto flex min-h-screen w-full max-w-[430px] cursor-pointer items-center justify-center bg-[#00172b]"
      onClick={() => navigate(next, { replace: true })}
    >
      <img src="/assets/logo.png" alt="Iron Minds" className="w-[406px] max-w-full object-contain" />
    </div>
  );
};
