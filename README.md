# 🔓 APK FLAG_SECURE Patcher

Kisi bhi APK ka **screenshot / screen-recording block** (`FLAG_SECURE`) hatao — **bina PC, bina root**.
APK upload karo → GitHub Actions patch karega → **signed, install-ready APK** wapas milega.

> **Live site:** https://omkar-bhalke.github.io/apk-fspatch/

---

## 🚀 Kaise kaam karta hai

```
Browser (index.html)                GitHub Actions                 Download
─────────────────────            ──────────────────────        ──────────────
APK upload  ──────────────►  Inbox release asset
                                    │
                             workflow trigger
                                    │
                          apktool d → smali patch
                                    │
                          apktool b → zipalign
                                    │
                          apksigner (v1+v2+v3)
                                    │
                     patched/ folder me commit  ──────────►  Pages se direct
                     Release bhi ban jati hai                download link
```

Sab kuch **GitHub par hi** chalta hai — tumhara phone sirf upload aur download karta hai.
Koi server, koi PC, koi root nahi.

---

## 📁 Folder structure

```
apk-fspatch/
├── index.html                  ← GitHub Pages UI (upload + list)
├── fspatch.sh                  ← asli patcher (apktool + python + apksigner)
├── keystore/fspatch.keystore   ← signing key (password: android (alias: fspatch))
├── input/                      ← upload ka temporary inbox (auto clean)
├── patched/                    ← ✅ SAARE PATCHED APK YAHAN SAVE HOTE HAIN
│   └── manifest.json           ← list (site isi ko padhta hai)
├── out/                        ← build ke waqt ka temp folder
└── .github/workflows/
    └── patch-apk.yml           ← GitHub Actions workflow
```

**Har naya patched APK** `patched/` me aata hai naam se:
```
<original-name>-<YYYYMMDD-HHMMSS>.apk
```
Purane APK delete nahi hote — sab **accumulate** hote hain, `manifest.json` me list badhti rehti hai (max 100 entries).

---

## ⚙️ Setup (ek baar)

### 1. Pages on karo

Repo → **Settings → Pages** → Source: `Deploy from a branch` → Branch: **main** / **/(root)** → **Save**

Ya ek command se:

```bash
bash setup-pages.sh <GITHUB_TOKEN>
```

1–2 minute me site live: `https://<username>.github.io/apk-fspatch/`

### 2. Token banao (site ke liye)

[github.com/settings/personal-access-tokens/new](https://github.com/settings/personal-access-tokens/new)

| Setting | Value |
|---|---|
| Repository access | Only select repositories → `apk-fspatch` |
| **Contents** | **Read and write** (APK upload + patched save) |
| **Actions** | **Read and write** (workflow run) |
| Expiration | 90 days |

Token site ke Step 1 me paste karo → **Connect & Save**.
Browser ke `localStorage` me rehta hai, kisi server par nahi jata.

> ⚠️ Token = password. Kisi ko na do. Kaam khatam → revoke kar do.

---

## 📱 Use kaise kare (token ki zaroorat nahi)

1. Site kholo → **📤 GitHub par APK daalo** button
2. APK drag karo → **Commit changes**
3. ~5 min wait (Actions tab me live dikhega)
4. Site par **Patched APKs** list → **⬇ Download**

Patched APK seedha **isi repo** ke `patched/` folder me save hota hai:
```
https://omkar-bhalke.github.io/apk-fspatch/patched/<name>-<timestamp>.apk
```

### Mode kaise chuno

Actions tab → *APK FLAG_SECURE Patcher* → **Run workflow**:

| Mode | Kya karta hai |
|---|---|
| `both` | literal + inject — **recommended** |
| `literal` | sirf constants / FLAG_SECURE value badalta hai |
| `inject` | Activity `onCreate`/`onResume` me hook |
| `check` | dry run — sirf report, APK nahi banta |

### Manual (UI ke bina)

```bash
# Actions tab → "APK FLAG_SECURE Patcher" → Run workflow
#   apk_url = koi bhi direct APK link
#   mode    = both
```

Ya APK ko `input/` folder me commit karo — push trigger khud chalu ho jayega.

---

## ⚠️ Zaroori baatein

- **Signature badal jata hai** → pehle purana app uninstall karo, ya MT Manager se **Replace** karo.
- **Data bachana hai?** → LSPatch + FLAG_SECURE remover module use karo (original signature rehta hai).
- **Packed APKs** (360 jiagu / libshell / DexHelper / libmobisec) → smali patch kaam nahi karega, script warning de dega.
- **95 MB se bada APK** → git folder me nahi jayega, sirf **Releases** me milega (link list me aa jayega).
- Sirf **apne app** ya jispar tumhe permission ho usi par use karo.

---

## 🔧 Troubleshooting

| Problem | Fix |
|---|---|
| `Token check fail` | Naya token — **Contents: Read and write** + **Actions: Read and write** |
| `input/ me koi .apk nahi mila` | APK upload hua hi nahi, dobara try karo |
| Build fail — `apktool b` error | APK packed/obfuscated hai — LSPatch route lo |
| `FLAG_SECURE nahi mila` | App native code (NDK) se flag set karti hai — smali me nahi milega |
| List khali hai | Pages on nahi hai — Settings → Pages dekho |
| `App not installed` | Purana app uninstall karo (signature mismatch) |

---

## 🧪 Local test (Termux)

```bash
pkg install -y apktool openjdk-17 python apksigner zipalign
bash fspatch.sh app.apk both
```

---

## 📄 License

MIT — apne risk par use karo.
