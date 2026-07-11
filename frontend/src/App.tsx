import { HashRouter, Routes, Route, Navigate } from "react-router-dom";
import { I18nProvider } from "./i18n";
import { AuthProvider, useAuth } from "./lib/session";
import { ToastProvider } from "./components/Toast";
import { Login } from "./screens/Login/Login";
import { Landing } from "./screens/Landing";
import { Onboarding, GuidedTasks } from "./screens/Onboarding/Onboarding";
import { ClientZone } from "./screens/ClientZone/ClientZone";
import ChooseCompany from "./screens/ChooseCompany";

function Protected({ children }: { children: JSX.Element }) {
  const { user, ready } = useAuth();
  if (!ready) return null; // avoid flicker during initial session check
  return user ? children : <Navigate to="/login" replace />;
}

function Routing() {
  const { user, ready } = useAuth();
  return (
    <Routes>
      <Route path="/login" element={ready && user ? <Navigate to="/app" replace /> : <Login />} />
      <Route path="/onboarding" element={<Onboarding />} />
      <Route path="/choose-company" element={<Protected><ChooseCompany /></Protected>} />
      <Route path="/app" element={<Protected><Landing /></Protected>} />
      <Route path="/tasks" element={<Protected><GuidedTasks /></Protected>} />
      <Route path="/zone" element={<Protected><ClientZone /></Protected>} />
      <Route path="*" element={<Navigate to="/login" replace />} />
    </Routes>
  );
}

export function App() {
  return (
    <I18nProvider>
      <AuthProvider>
        <ToastProvider>
          <HashRouter>
            <Routing />
          </HashRouter>
        </ToastProvider>
      </AuthProvider>
    </I18nProvider>
  );
}
