import React, { createContext, useContext, useState } from 'react';
import { apiSend } from '../lib/config';

export type UserRole = 'mine_worker' | 'shift_incharge' | 'safety_officer' | 'mine_manager';

export interface Profile {
  id: string;
  role: UserRole;
  name: string;
  shift: string;
  phone: string;
  dob: string;
  blood_group: string;
  address: string;
  working_area: string;
  designation?: string;
  assigned_zone?: string | null;
  rfid_tag?: string;
}

// URL slug <-> role, used by the role screen, the login screen and the route guard
export const ROLE_SLUGS: Record<string, UserRole> = {
  worker: 'mine_worker',
  'shift-in-charge': 'shift_incharge',
  'safety-officer': 'safety_officer',
  manager: 'mine_manager',
};

export const ROLE_META: Record<UserRole, { slug: string; label: string; idLabel: string; home: string }> = {
  mine_worker: { slug: 'worker', label: 'Mine Worker', idLabel: 'Miner Worker ID', home: '/worker' },
  shift_incharge: { slug: 'shift-in-charge', label: 'Shift In Charge', idLabel: 'Shift In Charge ID', home: '/shift-in-charge' },
  safety_officer: { slug: 'safety-officer', label: 'Safety Officer', idLabel: 'Safety Officer ID', home: '/safety-officer' },
  mine_manager: { slug: 'manager', label: 'Mine Manager', idLabel: 'Mine Manager ID', home: '/manager' },
};

interface AuthContextType {
  user: Profile | null;
  login: (role: UserRole, id: string) => Promise<{ success: boolean; error?: string }>;
  logout: () => void;
}

const STORAGE_KEY = 'mineos_profile';
const AuthContext = createContext<AuthContextType | undefined>(undefined);

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [user, setUser] = useState<Profile | null>(() => {
    try {
      const saved = localStorage.getItem(STORAGE_KEY);
      return saved ? (JSON.parse(saved) as Profile) : null;
    } catch {
      return null;
    }
  });

  const login = async (role: UserRole, id: string) => {
    try {
      const result = await apiSend<{ user: Profile }>('/api/auth/id-login', 'POST', { role, id });
      setUser(result.user);
      try {
        localStorage.setItem(STORAGE_KEY, JSON.stringify(result.user));
      } catch {
        // storage unavailable; session lasts until reload
      }
      return { success: true };
    } catch (err: any) {
      const offline = err?.name === 'TypeError' || err?.name === 'TimeoutError';
      return {
        success: false,
        error: offline ? 'Cannot reach the MineOS server. Check your connection and try again.' : err.message,
      };
    }
  };

  const logout = () => {
    setUser(null);
    try {
      localStorage.removeItem(STORAGE_KEY);
    } catch {
      // ignore
    }
  };

  return <AuthContext.Provider value={{ user, login, logout }}>{children}</AuthContext.Provider>;
};

export const useAuth = () => {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used within an AuthProvider');
  return ctx;
};
