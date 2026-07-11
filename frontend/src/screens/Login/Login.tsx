import { useEffect, useRef, useState, type FormEvent } from "react";
import { useNavigate } from "react-router-dom";
import { useI18n, type Lang } from "../../i18n";
import { useAuth } from "../../lib/session";
import { useToast } from "../../components/Toast";
import * as api from "../../lib/api";

const SSO = [
  { label: "G", color: "#DB4437", name: "Google" },
  { label: "A", color: "#1a1a1a", name: "Apple" },
  { label: "f", color: "#1877F2", name: "Facebook" },
  { label: "M", color: "#0078D4", name: "Microsoft" },
];

type Mode = "password" | "otp" | "reset1" | "reset2";

export function Login() {
  const { t, lang, setLang } = useI18n();
  const { signIn } = useAuth();
  const toast = useToast();
  const nav = useNavigate();

  const [mode, setMode] = useState<Mode>("password");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [force2fa, setForce2fa] = useState(false); // DEV: force the OTP challenge

  // Rotating banner
  const [adIdx, setAdIdx] = useState(0);
  const paused = useRef(false);
  useEffect(() => {
    const id = window.setInterval(() => {
      if (!paused.current) setAdIdx((i) => (i + 1) % t.ads.length);
    }, 4500);
    return () => window.clearInterval(id);
  }, [t.ads.length]);
  function pickAd(i: number) {
    paused.current = true; // pause on manual interaction (per handoff)
    setAdIdx(i);
  }

  function errMsg(status: number, serverMsg?: string): string {
    switch (status) {
      case 0: return t.errNet;
      case 400: return t.err400;
      case 401: return t.err401;
      case 403: return t.err403;
      case 423: return t.err423;
      default: return serverMsg || t.err5xx;
    }
  }

  // 2FA
  const [pending, setPending] = useState("");
  const [otp, setOtp] = useState<string[]>(["", "", "", "", "", ""]);
  const otpRefs = useRef<(HTMLInputElement | null)[]>([]);

  // Reset
  const [resetToken, setResetToken] = useState("");
  const [code, setCode] = useState("");
  const [newPw, setNewPw] = useState("");
  const [confirmPw, setConfirmPw] = useState("");

  async function doLogin(e: FormEvent) {
    e.preventDefault();
    if (!email || !password) { toast.show(t.err400, "error"); return; }
    setBusy(true);
    const r = await api.login(email.trim(), password, force2fa);
    setBusy(false);
    if (r.status === 200 && r.data?.otp_required && r.data?.pending) {
      setPending(r.data.pending);
      setOtp(["", "", "", "", "", ""]);
      setMode("otp");
      return;
    }
    if (r.status === 200 && r.data?.session) {
      signIn(r.data.session, r.data.user ?? null);
      if (r.data.lang === "fr" || r.data.lang === "en") setLang(r.data.lang as Lang);
      nav(r.data.company_choice_required ? "/choose-company" : "/app", { replace: true });
      return;
    }
    toast.show(errMsg(r.status, r.data?.message), "error");
  }

  async function doOtp(e: FormEvent) {
    e.preventDefault();
    const codeStr = otp.join("");
    if (codeStr.length < 6) return;
    setBusy(true);
    const r = await api.verifyOtp(pending, codeStr);
    setBusy(false);
    if (r.status === 200 && r.data?.session) {
      signIn(r.data.session, r.data.user ?? null);
      if (r.data.lang === "fr" || r.data.lang === "en") setLang(r.data.lang as Lang);
      nav(r.data.company_choice_required ? "/choose-company" : "/app", { replace: true });
      return;
    }
    toast.show(r.data?.message || t.err401, "error");
  }

  async function doResetRequest(e: FormEvent) {
    e.preventDefault();
    if (!email) { toast.show(t.err400, "error"); return; }
    setBusy(true);
    const r = await api.resetRequest(email.trim());
    setBusy(false);
    if (r.status === 200 && r.data?.reset_token) {
      setResetToken(r.data.reset_token);
      setMode("reset2");
      if (r.data.dev_code) toast.show("DEV code: " + r.data.dev_code, "info");
    } else {
      toast.show(errMsg(r.status, r.data?.message), "error");
    }
  }

  async function doResetVerify(e: FormEvent) {
    e.preventDefault();
    if (newPw.length < 8) { toast.show(t.resetNewPw + " ≥ 8", "error"); return; }
    if (newPw !== confirmPw) { toast.show("≠", "error"); return; }
    setBusy(true);
    const r = await api.resetVerify(resetToken, code.trim(), newPw);
    setBusy(false);
    if (r.status === 200) {
      toast.show(t.resetDone, "success");
      setMode("password"); setPassword(""); setCode(""); setNewPw(""); setConfirmPw("");
    } else {
      toast.show(r.data?.message || t.err5xx, "error");
    }
  }

  function onOtpChange(i: number, v: string) {
    const d = v.replace(/\D/g, "").slice(-1);
    const next = [...otp]; next[i] = d; setOtp(next);
    if (d && i < 5) otpRefs.current[i + 1]?.focus();
  }

  const ad = t.ads[adIdx];

  return (
    <div className="login">
      {/* Left brand panel */}
      <div className="login__brand">
        <img className="login__wave" src="./assets/popay-wave-blue.jpeg" alt="" />
        <div className="login__brandTop">
          <span className="login__logoChip"><img src="./assets/popay-logo-color.png" alt="Popay" /></span>
          <span className="login__divider" />
          <span className="login__brandName">Colibri</span>
        </div>

        <div className="login__tagline">
          <h1>{t.heroTitle}</h1>
          <p>{t.heroSub}</p>
        </div>

        <div className="ad">
          <div className="ad__slide" key={`ad-${adIdx}-${lang}`}>
            <div className="ad__pill">{ad.icon}</div>
            <div>
              <div className="ad__title">{ad.title}</div>
              <div className="ad__text">{ad.text}</div>
            </div>
          </div>
          <div className="ad__dots">
            {t.ads.map((_, i) => (
              <button key={i} aria-label={`slide ${i + 1}`} onClick={() => pickAd(i)}
                className={"ad__dot " + (i === adIdx ? "ad__dot--on" : "ad__dot--off")} />
            ))}
          </div>
        </div>

        <div className="login__stats">
          <div className="login__stat"><b>&gt;70.000</b><span>{t.statUsers}</span></div>
          <div className="login__stat"><b>&gt;40</b><span>{t.statCountries}</span></div>
          <div className="login__stat"><b>&gt;20</b><span>{t.statYears}</span></div>
        </div>
      </div>

      {/* Right panel */}
      <div className="login__panel">
        <div className="login__lang">
          <div className="langpill">
            {(["fr", "en"] as Lang[]).map((l) => (
              <button key={l} className={lang === l ? "on" : ""} onClick={() => setLang(l)}>
                {l === "fr" ? t.langFr : t.langEn}
              </button>
            ))}
          </div>
        </div>

        <div className="login__body">
          {mode === "password" && (
            <form className="login__card" onSubmit={doLogin}>
              <h2>{t.loginTitle}</h2>
              <p className="sub">{t.loginSub}</p>
              <div className="field">
                <label>{t.loginId}</label>
                <input type="text" placeholder={t.loginIdPh} value={email} onChange={(e) => setEmail(e.target.value)} autoFocus />
              </div>
              <div className="field">
                <label>{t.loginPw}</label>
                <input type="password" placeholder="••••••••" value={password} onChange={(e) => setPassword(e.target.value)} />
              </div>
              <div className="login__row">
                <label><input type="checkbox" defaultChecked disabled /> {t.otp2fa}</label>
                <button type="button" className="linkbtn" onClick={() => setMode("reset1")}>{t.forgot}</button>
              </div>
              <label style={{ display: "flex", alignItems: "center", gap: 7, fontSize: 12, color: "#9aa4b2", margin: "-6px 0 14px" }}>
                <input type="checkbox" checked={force2fa} onChange={(e) => setForce2fa(e.target.checked)} /> {t.force2fa}
              </label>
              <button className="btn-primary" disabled={busy}>{busy ? t.loggingIn : t.loginBtn}</button>

              <div className="sso__divider"><span className="line" /><span>{t.orSso}</span><span className="line" /></div>
              <div className="sso__grid">
                {SSO.map((s) => (
                  <button key={s.name} type="button" className="sso__btn" style={{ color: s.color }}
                    title={t.ssoSoon} onClick={() => toast.show(t.ssoSoon, "info")}>{s.label}</button>
                ))}
              </div>

              <div className="trycard">
                <div>
                  <b>{t.noAccount}</b>
                  <span>{t.noAccountSub}</span>
                </div>
                <button type="button" onClick={() => nav("/onboarding")}>{t.tryBtn}</button>
              </div>
            </form>
          )}

          {mode === "otp" && (
            <form className="login__card" onSubmit={doOtp}>
              <h2>{t.otpTitle}</h2>
              <p className="sub">{t.otpSub}</p>
              <div className="otp">
                {otp.map((v, i) => (
                  <input key={i} ref={(el) => { otpRefs.current[i] = el; }} inputMode="numeric" maxLength={1}
                    value={v} onChange={(e) => onOtpChange(i, e.target.value)}
                    onKeyDown={(e) => { if (e.key === "Backspace" && !otp[i] && i > 0) otpRefs.current[i - 1]?.focus(); }}
                    autoFocus={i === 0} />
                ))}
              </div>
              <button className="btn-primary" disabled={busy || otp.join("").length < 6}>{busy ? t.loggingIn : t.otpBtn}</button>
              <div style={{ marginTop: 14 }}>
                <button type="button" className="linkbtn" onClick={() => setMode("password")}>{t.otpBack}</button>
              </div>
            </form>
          )}

          {mode === "reset1" && (
            <form className="login__card" onSubmit={doResetRequest}>
              <h2>{t.resetTitle}</h2>
              <p className="sub">{t.resetSub}</p>
              <div className="field">
                <label>{t.resetEmail}</label>
                <input type="email" placeholder={t.loginIdPh} value={email} onChange={(e) => setEmail(e.target.value)} autoFocus />
              </div>
              <button className="btn-primary" disabled={busy}>{t.resetSend}</button>
              <div style={{ marginTop: 14 }}>
                <button type="button" className="linkbtn" onClick={() => setMode("password")}>{t.resetBack}</button>
              </div>
            </form>
          )}

          {mode === "reset2" && (
            <form className="login__card" onSubmit={doResetVerify}>
              <h2>{t.resetTitle}</h2>
              <p className="sub">{t.resetSub}</p>
              <div className="field">
                <label>{t.resetCode}</label>
                <input type="text" inputMode="numeric" value={code} onChange={(e) => setCode(e.target.value)} autoFocus />
              </div>
              <div className="field">
                <label>{t.resetNewPw}</label>
                <input type="password" value={newPw} onChange={(e) => setNewPw(e.target.value)} />
              </div>
              <div className="field">
                <label>{t.resetConfirm}</label>
                <input type="password" value={confirmPw} onChange={(e) => setConfirmPw(e.target.value)} />
              </div>
              <button className="btn-primary" disabled={busy}>{t.resetApply}</button>
              <div style={{ marginTop: 14 }}>
                <button type="button" className="linkbtn" onClick={() => setMode("password")}>{t.resetBack}</button>
              </div>
            </form>
          )}
        </div>
      </div>
    </div>
  );
}
