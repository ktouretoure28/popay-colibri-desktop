import { useAuth } from "../lib/session";
import { useI18n } from "../i18n";
import { useToast } from "../components/Toast";
import { useNavigate } from "react-router-dom";

export function Landing() {
  const { user, signOut } = useAuth();
  const { t } = useI18n();
  const toast = useToast();
  const nav = useNavigate();

  const first = (user?.email || "").split("@")[0] || "";

  async function doSignOut() {
    await signOut();
    nav("/login", { replace: true });
  }

  return (
    <div className="landing">
      <div className="landing__top">
        <div className="brand">
          <img src="./assets/popay-logo-white.png" alt="Popay" />
          <b>Colibri</b>
        </div>
        <button onClick={doSignOut}>{t.logout}</button>
      </div>

      <div className="landing__wrap">
        <h1>{t.welcome}{first ? `, ${first}` : ""}.</h1>
        <p className="sub">
          {t.landingSub}
          {user?.comp_name ? ` — ${user.comp_name}` : ""}
        </p>

        <div className="cards">
          <button className="card" onClick={() => nav("/zone")}>
            <div className="ic">🏢</div>
            <h3>{t.goClientZone}</h3>
            <p>{t.goClientZoneSub}</p>
          </button>

          <button className="card" onClick={() => nav("/tasks")}>
            <div className="ic">✅</div>
            <h3>{t.goTasks}</h3>
            <p>{t.goTasksSub}</p>
          </button>

          {/* Payroll back-office — out of scope for this batch */}
          <button className="card" disabled>
            <div className="ic">💶</div>
            <h3>{t.goPayroll}</h3>
            <p>{t.goPayrollSub}</p>
          </button>
        </div>

        <p className="center-note">Popay — Boost HR · Colibri Desktop</p>
      </div>
    </div>
  );
}
