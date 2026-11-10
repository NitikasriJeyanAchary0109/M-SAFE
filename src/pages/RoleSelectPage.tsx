import React from 'react';
import { useNavigate } from 'react-router-dom';
import { BrandHeader, DarkScreen } from '../components/ui';

const ROLES: Array<{ slug: string; label: string; art: 'left' | 'right' }> = [
  { slug: 'worker', label: 'MINE\nWORKERS', art: 'left' },
  { slug: 'shift-in-charge', label: 'SHIFT IN\nCHARGE', art: 'right' },
  { slug: 'safety-officer', label: 'SAFETY\nOFFICER', art: 'left' },
  { slug: 'manager', label: 'MINE\nMANAGER', art: 'right' },
];

export const RoleSelectPage: React.FC = () => {
  const navigate = useNavigate();
  return (
    <DarkScreen>
      <BrandHeader title="Role Selection" />
      <div className="mt-3 space-y-[17px] px-[31px]">
        {ROLES.map((r) => (
          <button
            key={r.slug}
            onClick={() => navigate(`/login/${r.slug}`)}
            className="block w-full rounded-[44px] bg-[#fafafa]/70 p-[8px] text-left transition active:scale-[0.98]"
          >
            <div
              className={`flex h-[143px] items-center justify-between rounded-[36px] bg-[#4f7c82]/80 px-4 ${
                r.art === 'right' ? 'flex-row-reverse' : ''
              }`}
            >
              <img src="/assets/role-illustration.svg" alt="" className={`h-[120px] w-[143px] object-contain ${r.art === 'right' ? '-scale-x-100' : ''}`} />
              <span className="whitespace-pre-line text-[16px] font-bold leading-[1.2] text-white">{r.label}</span>
            </div>
          </button>
        ))}
      </div>
    </DarkScreen>
  );
};
