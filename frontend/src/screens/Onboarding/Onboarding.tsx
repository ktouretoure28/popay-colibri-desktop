import { useEffect, useState } from "react";
import { useNavigate } from "react-router-dom";
import { useI18n, type Lang } from "../../i18n";
import { useAuth } from "../../lib/session";
import { useToast } from "../../components/Toast";
import * as api from "../../lib/api";

const fmt = (s: string, v: Record<string, string | number>) =>
  s.replace(/\{(\w+)\}/g, (_, k) => String(v[k] ?? ""));

type Phase = "welcome" | "wizard" | "creating" | "ready" | "app";
type Country = { code: string; value: string };
type Plan = { code: string; name: string; recommended: boolean; price_month: number; tagline: string };

const STEP_IDS = ["company", "you", "sso", "access", "billing", "contract"] as const;
const TASK_ORDER = ["PAY_ELEMENTS", "EMPLOYEES", "PAY_CALENDAR", "PAY_DETAILS", "TAX_SOCIAL", "APPROVAL"];
const TASK_ICON: Record<string, string> = {
  PAY_ELEMENTS: "🧾", EMPLOYEES: "👥", PAY_CALENDAR: "📅", PAY_DETAILS: "🏦", TAX_SOCIAL: "🏛️", APPROVAL: "✅",
};

export function Onboarding() {
  const { t, lang, setLang } = useI18n();
  const { signIn } = useAuth();
  const toast = useToast();
  const nav = useNavigate();
  const O = t.onb;

  const [phase, setPhase] = useState<Phase>("welcome");
  const [step, setStep] = useState(0);
  const [busy, setBusy] = useState(false);
  const [countries, setCountries] = useState<Country[]>([]);
  const [plans, setPlans] = useState<Plan[]>([]);
  const [draftToken, setDraftToken] = useState<string | null>(null);
  const [spaceState, setSpaceState] = useState<"" | "ok" | "taken">("");

  const [f, setF] = useState({
    company_name: "", space_identifier: "", legislation: "", registration_no: "", address: "",
    sector: "services", headcount: "51-200",
    first_name: "", last_name: "", email: "", phone: "", job_title: "",
    auth_method: "PASSWORD", password: "", sso: "",
    access_mode: "SELF",
    plan_code: "SCALEUP", billing_cycle: "MONTHLY", licences: 12,
    contract_accepted: false,
    downloaded: {} as Record<string, boolean>,
  });
  const set = (patch: Partial<typeof f>) => setF((p) => ({ ...p, ...patch }));

  useEffect(() => {
    api.onboarding("legislations", { lang }).then((r) => setCountries(r.data?.legislations || []));
    api.onboarding("plans", { lang }).then((r) => setPlans(r.data?.plans || []));
  }, [lang]);

  async function checkSpace(v: string) {
    if (!v) { setSpaceState(""); return; }
    const r = await api.onboarding("space-check", { identifier: v });
    setSpaceState(r.data?.available ? "ok" : "taken");
    if (r.data?.identifier) set({ space_identifier: r.data.identifier });
  }

  async function saveDraft(nextStep: number) {
    const payload = { ...f, downloaded: undefined };
    const r = await api.onboarding("save-draft", {
      draft_token: draftToken, email: f.email, lang, current_step: nextStep + 1, payload,
    });
    if (r.data?.draft_token) setDraftToken(r.data.draft_token);
  }

  const price = (() => {
    const p = plans.find((x) => x.code === f.plan_code);
    const base = p ? p.price_month : (f.plan_code === "SCALEUP" ? 15 : 9);
    const monthly = base * (f.licences || 1);
    return f.billing_cycle === "YEARLY" ? { n: monthly * 10, unit: O.perYear } : { n: monthly, unit: O.perMonth };
  })();

  function stepValid(i: number): boolean {
    if (i === 0) return !!(f.company_name && f.legislation && f.space_identifier && spaceState !== "taken");
    if (i === 1) return !!(f.first_name && f.email);
    if (i === 2) return f.auth_method === "SSO" ? !!f.sso : !!f.password;
    if (i === 3) return !!f.access_mode;
    if (i === 4) return true;
    if (i === 5) return f.contract_accepted;
    return false;
  }

  async function goStep(i: number) {
    if (i > step && !stepValid(step)) return;
    await saveDraft(i);
    setStep(i);
  }
  async function next() {
    if (!stepValid(step)) return;
    if (step < 5) { await goStep(step + 1); return; }
    await createInstance();
  }

  async function createInstance() {
    setBusy(true);
    setPhase("creating");
    const params = {
      first_name: f.first_name, last_name: f.last_name, email: f.email.trim(),
      password: f.password, phone: f.phone, job_title: f.job_title,
      company_name: f.company_name, registration_no: f.registration_no, address: f.address,
      sector: f.sector, headcount: f.headcount, legislation: f.legislation,
      auth_method: f.auth_method, access_mode: f.access_mode,
      plan_code: f.plan_code, billing_cycle: f.billing_cycle, licences: f.licences,
      contract_accepted: "Y", space_identifier: f.space_identifier, draft_token: draftToken,
    };
    const r = await api.onboarding("create-instance", params);
    setBusy(false);
    if (r.status === 201) {
      setPhase("ready");
    } else {
      setPhase("wizard"); setStep(5);
      toast.show(r.data?.message || t.err5xx, "error");
    }
  }

  async function openApp() {
    // Auto-login (password flow) then show guided tasks.
    if (f.auth_method === "PASSWORD" && f.password) {
      const r = await api.login(f.email.trim(), f.password);
      if (r.status === 200 && r.data?.session) {
        signIn(r.data.session, r.data.user ?? null);
        setPhase("app");
        return;
      }
    }
    // SSO or auto-login failed → go to login page.
    nav("/login", { replace: true });
  }

  const spaceUrl = `${f.space_identifier || "votre-espace"}.colibri.popay.hr`;
  const progress = Math.round((step / 6) * 100) + (stepValid(step) ? Math.round(100 / 6) : 0);

  /* ── WELCOME ─────────────────────────────────────────────────────────── */
  if (phase === "welcome") {
    return (
      <div className="onb-brand">
        <img className="onb-brand__wave" src="./assets/popay-wave-blue.jpeg" alt="" />
        <div className="onb-brand__in">
          <div className="onb-topbar">
            <div className="l"><img src="./assets/popay-logo-white.png" alt="Popay" /><span className="pill">Colibri edition</span></div>
            <div>
              <button className="link" onClick={() => setLang(lang === "fr" ? "en" : "fr")}>{lang === "fr" ? "EN" : "FR"}</button>
              <button className="link" onClick={() => nav("/login")}>← {O.backToLogin}</button>
            </div>
          </div>
          <div className="onb-hero">
            <div className="eyebrow">{O.welcomeEyebrow}</div>
            <h1>{O.welcomeTitle}</h1>
            <p>{O.welcomeLead}</p>
            <div className="onb-steps">
              {O.steps.map((s, i) => (
                <div className="onb-step" key={i}><span className="n">{i + 1}</span><div><b>{s.t}</b><span>{s.s}</span></div></div>
              ))}
            </div>
            <div className="onb-cta">
              <button className="btn-coral" onClick={() => setPhase("wizard")}>{O.start} →</button>
              <button className="link" onClick={() => nav("/login")}>{O.alreadyAccount}</button>
            </div>
            <div className="onb-statrow">
              <div><b>&gt;70.000</b><span>{t.statUsers}</span></div>
              <div><b>&gt;170</b><span>clients</span></div>
              <div><b>&gt;20</b><span>{t.statYears}</span></div>
            </div>
          </div>
        </div>
      </div>
    );
  }

  /* ── CREATING ────────────────────────────────────────────────────────── */
  if (phase === "creating") {
    return (
      <div className="onb-center">
        <img className="onb-brand__wave" src="./assets/popay-wave-blue.jpeg" alt="" />
        <div className="card">
          <div className="spinner" style={{ borderTopColor: "#009DC5", borderColor: "rgba(0,157,197,.25)" }} />
          <h2 className="popay" style={{ marginTop: 20 }}>{O.creating}</h2>
          <p style={{ color: "#4B5563" }}>{O.creatingSub}</p>
        </div>
      </div>
    );
  }

  /* ── READY ───────────────────────────────────────────────────────────── */
  if (phase === "ready") {
    return (
      <div className="onb-center">
        <img className="onb-brand__wave" src="./assets/popay-wave-blue.jpeg" alt="" />
        <div className="card">
          <div className="check72">✓</div>
          <div style={{ color: "#009DC5", fontWeight: 700, fontSize: 12, letterSpacing: ".06em", textTransform: "uppercase" }}>{O.readyEyebrow}</div>
          <h2 className="popay" style={{ margin: "8px 0 4px" }}>{fmt(O.readyTitle, { company: f.company_name })}</h2>
          <p style={{ color: "#4B5563", fontSize: 13 }}>{O.spaceAddr}</p>
          <div className="copybox">
            <code>https://{spaceUrl}</code>
            <button className="btn-sm" onClick={() => { navigator.clipboard?.writeText("https://" + spaceUrl); toast.show(O.copied, "success"); }}>{O.copy}</button>
          </div>
          <button className="btn-coral" onClick={openApp}>{O.openApp} →</button>
        </div>
      </div>
    );
  }

  /* ── APP (guided tasks) ──────────────────────────────────────────────── */
  if (phase === "app") return <GuidedTasks />;

  /* ── WIZARD ──────────────────────────────────────────────────────────── */
  const stepMeta = [
    { id: "company", label: O.s1, hint: O.s1h }, { id: "you", label: O.s2, hint: O.s2h },
    { id: "sso", label: O.s3, hint: O.s3h }, { id: "access", label: O.s4, hint: O.s4h },
    { id: "billing", label: O.s5, hint: O.s5h }, { id: "contract", label: O.s6, hint: O.s6h },
  ];

  return (
    <div className="wz">
      <div className="wz-top">
        <div className="l"><img src="./assets/popay-logo-color.png" alt="Popay" /><span className="title">{O.wizardTitle}</span></div>
        <div>
          <button className="link" onClick={async () => { await saveDraft(step); toast.show(O.saveExit, "info"); setPhase("welcome"); }}>{O.saveExit}</button>
          <button className="link" onClick={() => nav("/login")}>{O.backToLogin}</button>
        </div>
      </div>
      <div className="wz-prog"><div style={{ width: Math.min(progress, 100) + "%" }} /></div>
      <div className="wz-grid">
        <div className="wz-rail">
          <h3>{O.yourInstall}</h3>
          {stepMeta.map((m, i) => (
            <div key={m.id} className={"wz-railitem" + (i === step ? " active" : "") + (i < step ? " done" : "")} onClick={() => goStep(i)}>
              <span className="c">{i < step ? "✓" : i + 1}</span>
              <div><b>{m.label}</b><span>{m.hint}</span></div>
            </div>
          ))}
          <p style={{ fontSize: 12, color: "#6B7280", marginTop: 14 }}>💾 {O.autosave}</p>
        </div>

        <div className="wz-form">
          <div className="eyebrow">{fmt(O.stepOf, { n: step + 1 })}</div>

          {step === 0 && (<>
            <h2>{O.s1}</h2>
            <div className="field"><label>{O.companyName}</label><input className="wz-input" value={f.company_name} onChange={(e) => set({ company_name: e.target.value })} /></div>
            <div className="field"><label>{O.spaceId}</label>
              <input className="wz-input" value={f.space_identifier} placeholder="mon-entreprise"
                onChange={(e) => set({ space_identifier: e.target.value })} onBlur={(e) => checkSpace(e.target.value)} />
              <small style={{ color: spaceState === "taken" ? "#D13F59" : "#6B7280" }}>
                https://{spaceUrl} {spaceState === "ok" ? "· " + O.spaceAvail : spaceState === "taken" ? "· " + O.spaceTaken : ""}
              </small>
            </div>
            <div className="wz-row2">
              <div className="field"><label>{O.country}</label>
                <select className="wz-select" value={f.legislation} onChange={(e) => set({ legislation: e.target.value })}>
                  <option value="">—</option>
                  {countries.map((c) => <option key={c.code} value={c.code}>{c.value}</option>)}
                </select>
              </div>
              <div className="field"><label>{O.regNo}</label><input className="wz-input" value={f.registration_no} onChange={(e) => set({ registration_no: e.target.value })} /></div>
            </div>
            <div className="field"><label>{O.address}</label><input className="wz-input" value={f.address} onChange={(e) => set({ address: e.target.value })} /></div>
            <div className="wz-row2">
              <div className="field"><label>{O.sector}</label>
                <select className="wz-select" value={f.sector} onChange={(e) => set({ sector: e.target.value })}>
                  <option value="tech">Tech</option><option value="retail">Retail</option><option value="services">Services</option><option value="health">Santé</option><option value="other">Autre</option>
                </select></div>
              <div className="field"><label>{O.headcount}</label>
                <select className="wz-select" value={f.headcount} onChange={(e) => set({ headcount: e.target.value })}>
                  <option>1-10</option><option>11-50</option><option>51-200</option><option>200+</option>
                </select></div>
            </div>
          </>)}

          {step === 1 && (<>
            <h2>{O.s2}</h2>
            <div className="wz-row2">
              <div className="field"><label>{O.firstName}</label><input className="wz-input" value={f.first_name} onChange={(e) => set({ first_name: e.target.value })} /></div>
              <div className="field"><label>{O.lastName}</label><input className="wz-input" value={f.last_name} onChange={(e) => set({ last_name: e.target.value })} /></div>
            </div>
            <div className="field"><label>{O.emailPro}</label><input className="wz-input" type="email" value={f.email} onChange={(e) => set({ email: e.target.value })} /></div>
            <div className="wz-row2">
              <div className="field"><label>{O.phone}</label><input className="wz-input" value={f.phone} onChange={(e) => set({ phone: e.target.value })} /></div>
              <div className="field"><label>{O.jobTitle}</label><input className="wz-input" value={f.job_title} onChange={(e) => set({ job_title: e.target.value })} /></div>
            </div>
          </>)}

          {step === 2 && (<>
            <h2>{O.s3}</h2>
            <div className="wz-cards">
              <div className={"wz-card" + (f.auth_method === "SSO" ? " sel" : "")} onClick={() => set({ auth_method: "SSO" })}><b>🛡️ {O.authSso}</b><p>Microsoft Entra · Google Workspace · SAML</p></div>
              <div className={"wz-card" + (f.auth_method === "PASSWORD" ? " sel" : "")} onClick={() => set({ auth_method: "PASSWORD" })}><b>🔒 {O.authPwd}</b><p>{O.authPwdDesc}</p></div>
            </div>
            {f.auth_method === "PASSWORD" && (
              <div className="field" style={{ marginTop: 14 }}><label>{O.password}</label><input className="wz-input" type="password" value={f.password} onChange={(e) => set({ password: e.target.value })} /></div>
            )}
            {f.auth_method === "SSO" && (
              <div className="wz-cards" style={{ marginTop: 14 }}>
                {[["ms", "Microsoft Entra ID"], ["google", "Google Workspace"], ["saml", "SAML 2.0"]].map(([id, nm]) => (
                  <div key={id} className={"wz-card" + (f.sso === id ? " sel" : "")} onClick={() => set({ sso: id })}><b>{nm}</b></div>
                ))}
              </div>
            )}
          </>)}

          {step === 3 && (<>
            <h2>{O.s4}</h2>
            <div className="wz-cards">
              <div className={"wz-card" + (f.access_mode === "SELF" ? " sel" : "")} onClick={() => set({ access_mode: "SELF" })}><b>🔐 {O.accessSelf}</b></div>
              <div className={"wz-card" + (f.access_mode === "EMPLOYEE_PORTAL" ? " sel" : "")} onClick={() => set({ access_mode: "EMPLOYEE_PORTAL" })}><b>👥 {O.accessPortal}</b></div>
            </div>
          </>)}

          {step === 4 && (<>
            <h2>{O.s5}</h2>
            <div className="wz-seg" style={{ marginBottom: 16 }}>
              <button className={f.billing_cycle === "MONTHLY" ? "on" : ""} onClick={() => set({ billing_cycle: "MONTHLY" })}>{O.monthly}</button>
              <button className={f.billing_cycle === "YEARLY" ? "on" : ""} onClick={() => set({ billing_cycle: "YEARLY" })}>{O.yearly}</button>
            </div>
            <div className="wz-cards">
              {(plans.length ? plans : [{ code: "STARTER", name: "Starter", recommended: false, price_month: 9, tagline: "" }, { code: "SCALEUP", name: "Scale-up", recommended: true, price_month: 15, tagline: "" }]).map((p) => (
                <div key={p.code} className={"wz-plan" + (f.plan_code === p.code ? " sel" : "")} onClick={() => set({ plan_code: p.code })}>
                  {p.recommended && <span className="wz-badge">{O.recommended}</span>}
                  <b style={{ fontFamily: "var(--font-display)", fontSize: 17 }}>{p.name}</b>
                  <p style={{ color: "#6B7280", fontSize: 13, margin: "4px 0 0" }}>{p.tagline} · {p.price_month}€ {O.perMonth}/licence</p>
                </div>
              ))}
            </div>
            <div className="field" style={{ marginTop: 16, display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <label style={{ margin: 0 }}>{O.seats}</label>
              <div className="wz-stepper">
                <button onClick={() => set({ licences: Math.max(1, f.licences - 1) })}>−</button>
                <b>{f.licences}</b>
                <button onClick={() => set({ licences: f.licences + 1 })}>+</button>
              </div>
            </div>
            <div style={{ marginTop: 12, fontFamily: "var(--font-display)", fontWeight: 700, fontSize: 20, color: "#009DC5" }}>
              {O.total} : {price.n.toLocaleString("fr-FR")} € {price.unit}
            </div>
          </>)}

          {step === 5 && (<>
            <h2>{O.s6}</h2>
            <p style={{ color: "#4B5563" }}>{O.contractLead}</p>
            {[["service", O.docService], ["dpa", O.docDpa], ["mandate", O.docMandate]].map(([id, nm]) => (
              <div className="doc-row" key={id}>
                <span>📄 {nm}</span>
                <button className="btn-sm" onClick={() => { set({ downloaded: { ...f.downloaded, [id]: true } }); const b = new Blob([nm + " — Popay Colibri"], { type: "text/plain" }); const u = URL.createObjectURL(b); const a = document.createElement("a"); a.href = u; a.download = id + ".txt"; a.click(); }}>
                  {f.downloaded[id] ? "✓ " + O.downloaded : O.download}
                </button>
              </div>
            ))}
            <label className="rolechk" style={{ marginTop: 14 }}>
              <input type="checkbox" checked={f.contract_accepted} onChange={(e) => set({ contract_accepted: e.target.checked })} />
              {fmt(O.accept, { company: f.company_name || "—" })}
            </label>
          </>)}

          <div className="wz-nav">
            <button className="btn-sm" onClick={() => (step === 0 ? setPhase("welcome") : setStep(step - 1))}>{O.back}</button>
            <button className="btn-coral" disabled={!stepValid(step) || busy} onClick={next}>{step === 5 ? O.create : O.next}</button>
          </div>
        </div>
      </div>
    </div>
  );
}

/* ── Guided tasks (post-provisioning, authenticated) ───────────────────── */
export function GuidedTasks() {
  const { t } = useI18n();
  const { signOut } = useAuth();
  const toast = useToast();
  const nav = useNavigate();
  const O = t.onb;
  const [tasks, setTasks] = useState<{ task_code: string; status: string; current_screen: number }[]>([]);
  const [wiz, setWiz] = useState<{ code: string; screen: number } | null>(null);

  async function load() {
    const r = await api.execute("ONB_TASK_LIST");
    if (r.status === 200) {
      const list = r.data?.tasks || [];
      list.sort((a: any, b: any) => TASK_ORDER.indexOf(a.task_code) - TASK_ORDER.indexOf(b.task_code));
      setTasks(list);
    }
  }
  useEffect(() => { load(); }, []);

  const done = tasks.filter((x) => x.status === "READY").length;
  const pillClass = (s: string) => (s === "READY" ? "ps-ready" : s === "IN_PROGRESS" ? "ps-prog" : "ps-todo");
  const pillLabel = (s: string) => (s === "READY" ? O.statusReady : s === "IN_PROGRESS" ? O.statusProgress : O.statusTodo);

  async function saveWiz(code: string, screen: number, finish: boolean) {
    await api.execute("ONB_TASK_SAVE", { task_code: code, current_screen: screen, status: finish ? "READY" : "IN_PROGRESS" });
    await load();
  }

  async function doSignOut() { await signOut(); nav("/login", { replace: true }); }

  return (
    <div className="landing">
      <div className="landing__top">
        <div className="brand"><img src="./assets/popay-logo-white.png" alt="Popay" /><b>Colibri</b></div>
        <div>
          <button onClick={() => nav("/app")} style={{ marginRight: 10 }}>{O.openDashboard}</button>
          <button onClick={doSignOut}>{t.logout}</button>
        </div>
      </div>
      <div className="tasks-wrap">
        <h1 style={{ fontFamily: "var(--font-display)", fontSize: 26 }}>{O.tasksTitle}</h1>
        <p style={{ color: "#4B5563" }}>{fmt(O.tasksDone, { d: done, n: tasks.length || 6 })}</p>
        <div className="tasks-grid">
          {tasks.map((tk) => (
            <div className="task-card" key={tk.task_code}>
              <div className="ic">{TASK_ICON[tk.task_code] || "•"}</div>
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <b style={{ fontFamily: "var(--font-display)" }}>{O.taskNames[tk.task_code] || tk.task_code}</b>
                <span className={"pill-status " + pillClass(tk.status)}>{pillLabel(tk.status)}</span>
              </div>
              <button className="btn-sm" style={{ marginTop: 12 }} onClick={() => setWiz({ code: tk.task_code, screen: 1 })}>
                {tk.status === "READY" ? O.taskReview : tk.status === "IN_PROGRESS" ? O.taskContinue : O.taskStart}
              </button>
            </div>
          ))}
        </div>
        <div style={{ marginTop: 24 }}>
          <button className="btn-coral" disabled={done < (tasks.length || 6)} onClick={() => toast.show(t.soon, "info")}>{O.runPayroll}</button>
        </div>
      </div>

      {wiz && (
        <div className="ovl" onClick={() => setWiz(null)}>
          <div className="modal" onClick={(e) => e.stopPropagation()}>
            <h3>{O.taskNames[wiz.code]} — {fmt(O.taskScreenOf, { n: wiz.screen })}</h3>
            <p style={{ color: "#4B5563" }}>{O.autosave}</p>
            <div className="foot">
              <button className="btn-sm" onClick={() => (wiz.screen > 1 ? setWiz({ ...wiz, screen: wiz.screen - 1 }) : setWiz(null))}>{O.back}</button>
              <button className="btn-sm primary" onClick={async () => {
                if (wiz.screen < 3) { await saveWiz(wiz.code, wiz.screen + 1, false); setWiz({ ...wiz, screen: wiz.screen + 1 }); }
                else { await saveWiz(wiz.code, 3, true); setWiz(null); toast.show(O.statusReady, "success"); }
              }}>{wiz.screen < 3 ? O.next : O.markReady}</button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
