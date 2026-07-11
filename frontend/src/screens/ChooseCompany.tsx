import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import * as api from "../lib/api";
import { useI18n } from "../i18n";
import { useToast } from "../components/Toast";

// Shown right after login ONLY when the user has several companies and no
// default yet. Picking one persists it as the default (server-side) and enters.
export default function ChooseCompany() {
  const { t } = useI18n();
  const Z = t.cz;
  const toast = useToast();
  const nav = useNavigate();
  const [list, setList] = useState<api.CompanyItem[]>([]);
  const [ready, setReady] = useState(false);
  const [busy, setBusy] = useState<number | null>(null);

  useEffect(() => {
    (async () => {
      const r = await api.companies();
      if (r.status === 200) {
        const cs: api.CompanyItem[] = r.data?.companies || [];
        // If somehow there's a single company (or one already active), skip the chooser.
        if (cs.length <= 1 || (r.data?.active_comp_id != null)) { nav("/app", { replace: true }); return; }
        setList(cs);
      } else if (r.status === 401) {
        nav("/login", { replace: true }); return;
      }
      setReady(true);
    })();
  }, []);

  async function choose(id: number) {
    setBusy(id);
    const r = await api.switchCompany(id);
    setBusy(null);
    if (r.status === 200) { nav("/app", { replace: true }); }
    else toast.show(r.data?.message || t.err5xx, "error");
  }

  const roleLabel = (r: string) => (Z as any)["role" + r.charAt(0).toUpperCase() + r.slice(1)] || r;
  if (!ready) return null;

  return (
    <div className="choose">
      <div className="choose__card">
        <img className="choose__logo" src="./assets/popay-logo-color.png" alt="Popay" />
        <h1>{Z.chooseTitle || "Choisissez une société"}</h1>
        <p className="sub">{Z.chooseSubtitle || "Vous avez accès à plusieurs sociétés. Sélectionnez celle sur laquelle travailler — elle deviendra votre société par défaut."}</p>
        <div className="choose__list">
          {list.map((c) => (
            <button key={c.comp_id} className="choose__item" disabled={busy !== null} onClick={() => choose(c.comp_id)}>
              <span className="choose__ic"><i className="fa-solid fa-building" /></span>
              <div style={{ flex: 1, minWidth: 0 }}>
                <b>{c.comp_name}</b>
                <span>{(c.roles || []).map(roleLabel).join(" · ") || "—"}</span>
              </div>
              {busy === c.comp_id
                ? <i className="fa-solid fa-spinner fa-spin" />
                : <i className="fa-solid fa-chevron-right" />}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
}
