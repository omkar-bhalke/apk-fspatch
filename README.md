# APK FLAG_SECURE Patcher

Site: **https://omkar-bhalke.github.io/apk-fspatch/**

APK daalo → `apk/` folder me save → GitHub Actions patch karta hai → signed APK `patched/` me download.

---

## Kaise chalta hai (user ke liye)

1. Site kholo — khulte hi APK maangta hai (ya drop zone par tap karo).
2. APK chuno. Bas. Baaki sab automatic:
   - APK GitHub par upload hota hai
   - workflow use **`apk/`** folder me save karta hai
   - `fspatch.sh` usi APK par chalta hai (FLAG_SECURE patch)
   - naya signed APK **`patched/`** folder + Release me aa jata hai
   - site par download button aa jata hai
3. APK download karke install karo (signature badla hai → pehle purana app uninstall karo).

### Pehli baar: token (sirf ek baar)

Site ko tumhare repo me likhne ke liye ek token chahiye (browser me save ho jata hai):

1. https://github.com/settings/personal-access-tokens/new
2. Repository access → **Only select repositories** → `apk-fspatch`
3. Permissions → **Contents: Read and write** + **Actions: Read and write**
4. Generate → copy → site par paste → Connect

Token hataana ho to site ke Advanced me "Token hatao" ya GitHub → Settings → Developer settings → revoke.

### Bina token (manual, 2 extra tap)

Site par "Bina token: GitHub par upload" → APK `input/` folder me daal ke Commit changes.
Workflow khud chalu ho jayega, APK `apk/` me chala jayega aur patched APK `patched/` me aayega.

---

## Folders

| Folder | Kya hai |
|---|---|
| `apk/` | Tumhare original uploaded APKs (archive) |
| `patched/` | Patched + signed APKs + `manifest.json` (site isi se list banati hai) |
| `input/` | Sirf manual/token-free upload ka inbox — workflow ise `apk/` me move kar deta hai |
| `keystore/` | Signing key (patch ke baad APK isi se sign hota hai) |
| `out/` | Build ke beech ka temp (git me nahi jata) |

## Patch modes

- `both` (default) — literal constants + inject hook
- `literal` — sirf constants / flag
- `inject` — Activity onCreate/onResume hook
- `check` — dry run, sirf report (koi APK generate nahi)

## Limits / dhyan

- Rebuild ke baad **signature badal jata hai** → pehle purana app uninstall (ya MT Manager "Replace"). Data bachana ho to **LSPatch** route.
- **Packed APKs** (360 jiagu / libshell / DexHelper) me smali patch kaam nahi karta — workflow warning dega.
- 95MB se bada APK git me save nahi hota (GitHub limit) — wo Release me rehta hai, patch phir bhi hota hai.
- Sirf apne app ya jispar permission ho usi par use karo.

## Local test

```bash
bash fspatch.sh app.apk          # both
bash fspatch.sh app.apk check    # dry run
```

Needs: java 17, apktool, apksigner, zipalign, python3.
