import React from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AuthProvider, ROLE_META, UserRole, useAuth } from './context/AuthContext';
import { SplashPage } from './pages/SplashPage';
import { RoleSelectPage } from './pages/RoleSelectPage';
import { LoginPage } from './pages/LoginPage';
import { WorkerDashboardPage, WorkerProfilePage } from './pages/WorkerPages';
import { ManagerPage, StaffHomePage, StaffProfilePage } from './pages/StaffPages';
import { CreatePage } from './pages/CreatePages';

// Sends signed-out visitors to role selection, and signed-in users away from other roles' screens
const RequireRole: React.FC<{ roles: UserRole[]; children: React.ReactNode }> = ({ roles, children }) => {
  const { user } = useAuth();
  if (!user) return <Navigate to="/roles" replace />;
  if (!roles.includes(user.role)) return <Navigate to={ROLE_META[user.role].home} replace />;
  return <>{children}</>;
};

const OFFICERS: UserRole[] = ['safety_officer', 'mine_manager'];

export function App() {
  return (
    <AuthProvider>
      <BrowserRouter>
        <div className="min-h-screen bg-[#0b1c26]">
          <Routes>
            <Route path="/" element={<SplashPage />} />
            <Route path="/roles" element={<RoleSelectPage />} />
            <Route path="/login/:slug" element={<LoginPage />} />

            <Route path="/worker" element={<RequireRole roles={['mine_worker']}><WorkerDashboardPage /></RequireRole>} />
            <Route path="/worker/profile" element={<RequireRole roles={['mine_worker']}><WorkerProfilePage /></RequireRole>} />

            <Route path="/shift-in-charge" element={<RequireRole roles={['shift_incharge']}><StaffHomePage /></RequireRole>} />
            <Route path="/shift-in-charge/profile" element={<RequireRole roles={['shift_incharge']}><StaffProfilePage /></RequireRole>} />

            <Route path="/safety-officer" element={<RequireRole roles={['safety_officer']}><StaffHomePage /></RequireRole>} />
            <Route path="/safety-officer/profile" element={<RequireRole roles={['safety_officer']}><StaffProfilePage /></RequireRole>} />

            <Route path="/manager" element={<RequireRole roles={['mine_manager']}><ManagerPage /></RequireRole>} />

            <Route path="/create/worker" element={<RequireRole roles={OFFICERS}><CreatePage kind="worker" /></RequireRole>} />
            <Route path="/create/shift-in-charge" element={<RequireRole roles={OFFICERS}><CreatePage kind="shift_incharge" /></RequireRole>} />
            <Route path="/create/safety-officer" element={<RequireRole roles={['mine_manager']}><CreatePage kind="safety_officer" /></RequireRole>} />

            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </div>
      </BrowserRouter>
    </AuthProvider>
  );
}

export default App;
