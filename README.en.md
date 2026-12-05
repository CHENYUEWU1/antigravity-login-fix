# Antigravity Login Troubleshooting

**Not a broken account, not a bad node — the traffic isn't proxied, and the verification screen is the wrong one.**

[中文](README.md) · [Verify-flow deep dive](docs/verify-flow.md)

![three-layer model](docs/images/root-cause-layers.svg)

---

## Two findings that matter

**① `language_server.exe` ignores the Windows system proxy**

The process making the requests isn't `Antigravity.exe` — it's the Go child `language_server.exe`. Your system proxy setting is invisible to it, so it connects straight to Google IPs. That's why the browser works while login spins forever.

**② Same verification, different entry, different options**

![verification entry comparison](docs/images/verify-entry-comparison.svg)

Clicking `Verify` inside Antigravity gives you QR scan + "send an SMS" only. Entering from Cloud Console → Cloud Shell reveals an extra option: **"Verify your phone number — using a code"**. If you can only receive SMS, that's the one you need.

---

## Locate your layer in 30 seconds

Search `%APPDATA%\Antigravity\logs\language_server.log`:

| Found | Layer | Do |
|---|---|---|
| `dial tcp … i/o timeout` | network | [① proxy the process](#-proxy-the-process) |
| `challenge/iap/qrcode` + asks for SMS | verification entry | [② use the Cloud Shell entry](#-use-the-cloud-shell-entry) |
| `failure_kind=ineligible` with `has_token=true` | verification / eligibility | ② then ③ |
| `Detected location:` | region judgement | cleaner residential exit, or another account |
| `Unable to access Google Cloud … 2SV` | 2SV disabled | [③ enable 2SV](#-enable-2-step-verification) |

> Each fix surfaces the next layer's error. That's progress, not regression.

---

## ① Proxy the process

The launcher **rejects** `--proxy-server` (exits with `bad option`), so environment variables are the only route:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/set-proxy.ps1 -Port 7897
```

Or manually:

```bat
setx HTTP_PROXY  http://127.0.0.1:7897
setx HTTPS_PROXY http://127.0.0.1:7897
setx ALL_PROXY   socks5://127.0.0.1:7897
setx NO_PROXY    127.0.0.1,localhost,::1
```

Quit Antigravity fully (including `language_server.exe`), then relaunch.

> `NO_PROXY` must include `127.0.0.1`, otherwise the OAuth callback gets swallowed by the proxy and login waits forever.

**Verify** (don't trust the browser):

```powershell
powershell -ExecutionPolicy Bypass -File scripts/diagnose.ps1
```

You want ESTABLISHED connections from `language_server.exe` to `127.0.0.1:7897`, and no new `dial tcp` failures.

---

## ② Use the Cloud Shell entry

1. Sign in to the affected account → open <https://console.cloud.google.com/>
2. Click the **Cloud Shell terminal icon `[>_]`** at top right
3. During startup a **new tab** opens with the verification page
4. Choose **"Verify your phone number"**
5. Enter number → receive 6-digit code → submit
6. Back in Antigravity, click **Sign in again**

First Cloud Shell startup takes 30–60 seconds to provision a container.

> ⚠️ **Never run a "QR downgrade" tool on the page Antigravity opens.** That page lacks the session tokens, so the tool fails with `could not extract SNlM0e / Qzxixc / TL`. Wrong entry, not broken tool.

---

## ③ Enable 2-Step Verification

Google Cloud has required 2SV since 2026-10-19; accounts without it are blocked at `enable-mfa` — and ② depends on Cloud Console. Chained prerequisite.

<https://myaccount.google.com/signinoptions/twosv> → add phone / authenticator / Google prompt.

> The phone-side prompt may not respond on restricted networks. Use **SMS or voice code**, or an **authenticator app** — none require you to send anything.

---

## Acceptance checklist

- [ ] ESTABLISHED connections from `language_server.exe` to the local proxy
- [ ] No more `dial tcp … i/o timeout`
- [ ] `rpc=has_auth_token has_token=true`
- [ ] Both `callback_received` and `code_exchanged` present
- [ ] No `failure_kind=ineligible`
- [ ] Model list populated (e.g. `Gemini …`), new conversation works

---

## Pitfalls

| Symptom | Cause | Fix |
|---|---|---|
| `bad option: --proxy-server` | launcher allowlist | env vars only |
| Still timing out | app not restarted | quit fully, including the child process |
| Login hangs on callback | `NO_PROXY` missing loopback | add `127.0.0.1,localhost,::1` |
| Env value has quotes | `setx` stored them literally | `reg query HKCU\Environment`, no quotes |
| `ineligible` persists after switching nodes | account-level judgement | ② and ③; possibly another account |
| QR downgrade tool always fails | missing `SNlM0e` token | enter via Cloud Shell |
| Phone prompt does nothing | relies on Google services | SMS / voice / authenticator |

---

## Scripts

| Script | Purpose |
|---|---|
| `scripts/diagnose.ps1` | read-only: proxy port, connection routing, log signatures, per-item conclusions |
| `scripts/set-proxy.ps1` | write user-level proxy env vars |
| `scripts/clear-proxy.ps1` | remove them |
| `scripts/start-antigravity-with-proxy.cmd` | launch with proxy, process-local only |
| `scripts/sanitize-log.ps1` | redact emails / tokens / paths / LAN IPs before sharing logs |

**Sanitize before posting logs.** It cannot catch proxy node names, subscription domains or Cloud project IDs — check those by hand.

---

## Optional: Chinese UI

The main UI is a custom React hub; `locales/zh-CN.pak` only affects native menus. Full localization requires a third-party pack that repacks `resources/app.asar` — **back it up first**, and re-run after client upgrades.

See [qqxpee/antigravity2-cn](https://github.com/qqxpee/antigravity2-cn) or [Ace2025001/antigravity-desktop-zhcn](https://github.com/Ace2025001/antigravity-desktop-zhcn).

---

## Credits

- [yuaotian/antigravity-proxy](https://github.com/yuaotian/antigravity-proxy) · [Wait4Rain/antigravity-2.0-no-tun-login-proxy](https://github.com/Wait4Rain/antigravity-2.0-no-tun-login-proxy) — injection approach; identified `language_server.exe` as the real client
- [havenicec/google-qr-sms-helper](https://github.com/havenicec/google-qr-sms-helper) — documents why verification must start from Cloud Shell
- [qqxpee/antigravity2-cn](https://github.com/qqxpee/antigravity2-cn) · [Ace2025001/antigravity-desktop-zhcn](https://github.com/Ace2025001/antigravity-desktop-zhcn) — localization

Tested on Windows 10/11 + Antigravity 2.38.0.

---

## Disclaimer

For fixing your own account on your own machine. No payment bypass, no account sharing, no regional licensing circumvention. All log excerpts are hand-edited; no real accounts, tokens, paths or node names are included.

MIT License
