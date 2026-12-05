# Antigravity Login Troubleshooting

> Fixing **Google Antigravity** desktop login failures on Windows: endless spinner,
> `Further action is required`, `verify your account`, and `ineligible`.
>
> Every conclusion here was verified against real logs, layer by layer — not a list of "try this".

[中文文档](README.md) · [Verify-flow deep dive](docs/verify-flow.md) · [Localization](docs/localization.md) · [Privacy / log sanitizing](docs/privacy.md)

---

## Table of contents

- [What this repo solves](#what-this-repo-solves)
- [Identify your layer](#identify-your-layer)
- [The three-layer model](#the-three-layer-model)
- [Solution A: make language_server use your proxy](#solution-a-make-language_server-use-your-proxy)
- [Solution B: get the "receive SMS" verification](#solution-b-get-the-receive-sms-verification)
- [Solution C: enable 2-Step Verification](#solution-c-enable-2-step-verification)
- [Solution D: Chinese UI (optional)](#solution-d-chinese-ui-optional)
- [Diagnostic script](#diagnostic-script)
- [Acceptance checklist](#acceptance-checklist)
- [Pitfalls](#pitfalls)
- [Credits](#credits)
- [Disclaimer](#disclaimer)

---

## What this repo solves

| Symptom | Log signature / UI |
|---|---|
| Spinner, then failure after minutes | `dial tcp 172.217.x.x:443: i/o timeout` |
| *Further action is required* | `failure_kind=ineligible` |
| QR code demanding you **send** an SMS | `accounts.google.com/v3/signin/challenge/iap/qrcode` |
| Phone confirmed, but desktop still stuck | `reason=ineligible valid=false` |
| Cloud Console refuses to open | `Access to Google Cloud is blocked … 2-Step Verification required` |

**Short version**: your browser reaching Google does not mean Antigravity can. The process that actually makes the requests is `language_server.exe`, and it ignores the Windows system proxy. On top of that, the verification screen you land on may only offer "scan QR + send an SMS".

---

## Identify your layer

Logs (Windows):

```text
%APPDATA%\Antigravity\logs\language_server.log
%APPDATA%\Antigravity\logs\main.log
```

Search for these keywords:

```text
dial tcp                    → network layer not proxied   → Solution A
code_exchanged / callback   → OAuth itself works          → not a network issue
failure_kind=ineligible     → eligibility layer           → Solutions B + C
challenge/iap/qrcode        → wrong verification entry    → Solution B
Detected location: CN       → region/IP judgement         → Solution A (cleaner exit IP)
```

> The log is truncated on every launch. Copy it aside before experimenting.

---

## The three-layer model

![three-layer model](docs/images/root-cause-layers.svg)

**Layer 1 — Network.** `language_server.exe` resolves DNS itself and connects to Google IPs directly. `ProxyEnable=1` in the registry is invisible to it. Symptom: `dial tcp … i/o timeout`, repeating every 10–20 seconds.

**Layer 2 — Verification method.** The authorization code exchange *succeeds* (`has_token=true`), then Google inserts a device-trust ("upleveling") challenge. Clicking `Verify` inside Antigravity lands you on `/challenge/iap/qrcode`, which only offers "scan the QR code and **send** an SMS". Anyone who can only receive SMS is stuck.

**Layer 3 — Eligibility.** `loadCodeAssist` returns `location=""` and `tier=""`, or `reason=ineligible`. This is either region judgement (`Detected location:`) or the account lacking Code Assist entitlement.

The layers are passed **in order**. While the network is broken you cannot even see layers 2 and 3. New errors appearing after each fix is progress, not regression.

---

## Solution A: make language_server use your proxy

### Why environment variables

Go programs read `HTTP_PROXY` / `HTTPS_PROXY` / `ALL_PROXY`. Inject them into Antigravity's parent process and `language_server.exe` inherits them.

Antigravity's launcher has an **argument allowlist** — passing `--proxy-server=…` exits with `bad option`. Environment variables are the only route.

### Steps (Windows)

**Option 1 — persistent, user-level**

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

> `NO_PROXY` **must** include loopback addresses, otherwise the OAuth callback to `127.0.0.1` gets swallowed by the proxy and login hangs waiting for a callback that never arrives.

**Option 2 — this launch only, nothing persisted**

```bat
scripts\start-antigravity-with-proxy.cmd
```

### Verify (do not trust the browser)

```powershell
powershell -ExecutionPolicy Bypass -File scripts/diagnose.ps1
```

Two things must be true:

1. `language_server.exe` has **ESTABLISHED** connections to `127.0.0.1:<proxy port>`
2. `dial tcp … i/o timeout` stops appearing in the log

---

## Solution B: get the "receive SMS" verification

**This is the core of the repository.** The same Google verification offers completely different methods depending on which entry point you came from.

![verification entry comparison](docs/images/verify-entry-comparison.svg)

| Entry | Page | Offers | Outcome |
|---|---|---|---|
| `Verify` inside Antigravity | `/v3/signin/challenge/iap/qrcode` | QR scan only, "you may need to **send** a verification code" | Dead end if you cannot send SMS |
| **Cloud Console → Cloud Shell** | `/uplevelingstep/selection` | QR scan **and** **"Verify your phone number — using a code"** | Just receive an SMS |

### Steps

1. Sign in to the affected Google account in a browser
2. Open <https://console.cloud.google.com/>
   - If it is blocked by *2-Step Verification required*, do [Solution C](#solution-c-enable-2-step-verification) first
3. Click the **Cloud Shell terminal icon `[>_]`** at the top right
4. During Cloud Shell startup, a **new tab** opens with the verification page
5. Choose **"Verify your phone number"**
6. Enter your number → receive a 6-digit code → submit
7. Back in Antigravity, click **Sign in again**

### Why the Cloud Shell entry works

`uplevelingstep/selection` is Google's *method selector*. It natively includes phone-number verification. The QR page that Antigravity triggers is a different flow with nested `continue` redirects, and keeps you on "scan and send".

**Therefore: never run a "QR downgrade" tool on the page Antigravity opens.** That page lacks the required session tokens, and the tool will fail with `未能从二维码页面提取出 SNlM0e / Qzxixc / TL 参数` (could not extract SNlM0e / Qzxixc / TL from the QR page).

---

## Solution C: enable 2-Step Verification

Google Cloud has required 2SV since 2026-10-19. Accounts without it are blocked at the `enable-mfa` page — and **Solution B depends on Cloud Console access**. This is a chained prerequisite.

1. Open <https://myaccount.google.com/signinoptions/twosv>
2. Add a method: phone number (SMS), authenticator app, or Google prompt
3. Complete setup

Verify by reopening <https://console.cloud.google.com/> — the title should read `… – Google Cloud Console`, not *Access blocked*.

> If the phone-side "Google prompt" does nothing (common on restricted networks), use **SMS / voice call / authenticator app** instead. None of those require you to send anything.

---

## Solution D: Chinese UI (optional)

Antigravity's main UI is a custom React hub; `locales/zh-CN.pak` only affects native menus. See [docs/localization.md](docs/localization.md).

Key points: the packer rewrites `resources/app.asar` — **always back it up first**, and re-run after client upgrades.

---

## Diagnostic script

```powershell
powershell -ExecutionPolicy Bypass -File scripts/diagnose.ps1
```

Read-only. Reports proxy port ownership, whether `language_server` is proxied, log signatures, and a per-item conclusion with the next action.

Companion scripts:

| Script | Purpose |
|---|---|
| `scripts/set-proxy.ps1` | write user-level proxy env vars |
| `scripts/clear-proxy.ps1` | remove them |
| `scripts/start-antigravity-with-proxy.cmd` | launch with proxy, process-local only |
| `scripts/sanitize-log.ps1` | redact emails / tokens / paths / LAN IPs before sharing logs |

---

## Acceptance checklist

- [ ] `language_server.exe` has ESTABLISHED connections to the local proxy
- [ ] `dial tcp … i/o timeout` no longer appears
- [ ] `[auth-status] rpc=has_auth_token has_token=true`
- [ ] Both `callback_received` and `code_exchanged` appear
- [ ] No more `failure_kind=ineligible`
- [ ] Model list is populated (e.g. `Gemini …`)
- [ ] A new conversation can be created

---

## Pitfalls

| Symptom | Cause | Fix |
|---|---|---|
| `bad option: --proxy-server=…` | launcher rejects Electron flags | env vars only |
| Still timing out after setting vars | app not restarted | quit fully, including `language_server.exe` |
| Login hangs on callback | `NO_PROXY` missing `127.0.0.1` | add `127.0.0.1,localhost,::1` |
| Env value has quotes | `setx` stored them literally | check with `reg query HKCU\Environment`, no quotes allowed |
| `ineligible` persists after switching nodes | judgement is account-level | Solutions B + C; possibly another account |
| QR downgrade tool always fails | page lacks `SNlM0e` token | use the Cloud Shell entry |
| Cloud Console blocked | 2SV not enabled | Solution C |
| Phone prompt does nothing | push relies on Google services | use SMS / voice / authenticator |
| Client won't start after localization | `app.asar` mismatch | run the pack's restore script |

---

## Credits

- [yuaotian/antigravity-proxy](https://github.com/yuaotian/antigravity-proxy) — `version.dll` injection approach
- [Wait4Rain/antigravity-2.0-no-tun-login-proxy](https://github.com/Wait4Rain/antigravity-2.0-no-tun-login-proxy) — identifies `language_server.exe` as the real client
- [havenicec/google-qr-sms-helper](https://github.com/havenicec/google-qr-sms-helper) — documents why downgrade must start from Cloud Shell
- [qqxpee/antigravity2-cn](https://github.com/qqxpee/antigravity2-cn) — ASAR-based localization
- [Ace2025001/antigravity-desktop-zhcn](https://github.com/Ace2025001/antigravity-desktop-zhcn) — localization pack with a switcher

---

## Disclaimer

- Intended for fixing **your own account on your own machine**. It does not bypass payment, share accounts, or circumvent regional licensing.
- Use proxies in compliance with local law and your provider's terms.
- Localization packs are third-party modifications of client files — evaluate the risk and keep backups.
- All log excerpts in this repository are hand-edited; no real accounts, tokens, paths, or node names are included.

MIT License
