# APK FLAG_SECURE Patcher (GitHub Actions)

Kisi bhi APK ka screenshot / screen-record block (FLAG_SECURE) hatane wala **universal patcher**.
Sab kuch GitHub ke server par chalta hai — phone par kuch install nahi karna, na root, na Termux.

APK daalo → workflow khud patch karega → **naya signed APK** download link mil jayega.

---

## Kaise use kare (sabse easy — 3 steps)

### Tarika A: upload karke (recommended)

1. Repo kholo → **`input`** folder me jao
2. **Add file → Upload files** → apna APK drag/drop karke **Commit changes**
3. ~2-4 minute wait karo → **Releases** section kholo → wahan se patched APK download karo

Bas. Har baar naya APK chahiye to `input/` me naya file daal do (purana delete kar dena).

### Tarika B: link se

1. **Actions** tab → `APK FLAG_SECURE Patcher` → **Run workflow**
2. `apk_url` me APK ka direct download link paste karo → Run
3. Release me result aa jayega

### Sirf check karna hai (patch nahi)

Run workflow me `mode = check` chuno. Batayega kitne FLAG_SECURE hits mile — kuch change nahi karega.

---

## Direct download link

Har run ke baad ek **Release** banti hai:

```
https://github.com/<username>/apk-fspatch/releases/latest
```

Yahi link phone par kholo, APK tap karke install kar lo.

## Install karte waqt

- Signature naya hai (apna debug key) → **pehle purana app uninstall** karna padega
- Data bachana hai? → **MT Manager** se "APK sign kar ke install" ya LSPatch route use karo
- Banking / signature-verify wali app patched build refuse kar sakti hai — wahan ye tool kaam nahi karega

---

## Kaise kaam karta hai

`fspatch.sh` ye 4 tarike se dhundhta hai:

| Engine | Kya karta hai |
|---|---|
| **literal** | `const/16 vX, 0x2000` → `const/16 vX, 0x0` (FLAG_SECURE constant hatao) |
| **field** | `FLAG_SECURE` field reference wali instruction nop kar deta hai |
| **setSecure** | `setSecure(...)` calls neutralize |
| **inject** | `Activity.onCreate/onResume` me `window.clearFlags(FLAG_SECURE)` inject karta hai (agar app khud set karti hai) |

Resources ko touch nahi karta (`apktool d -r`) — sirf DEX/smali rebuild hota hai, isliye
resource-build wale 90% failures avoid ho jate hain.

Fir: `zipalign -p 4` → `apksigner` **v1 + v2 + v3**.

---

## Kab kaam NAHI karega

- **Native .so block** — kuch app C++ side se screenshot rokte hain → smali me 0 hits → LSPatch + FLAG_SECURE remover module chahiye
- **Packed APK** (360 jiagu, libshell, DexHelper) — code runtime par decrypt hota hai, static patch fail
- **Signature verification** (banking, PairIP games) — repack ke baad app khud refuse karegi

---

## Files

```
fspatch.sh                      # main patcher
.github/workflows/patch-apk.yml # GitHub Actions
input/                          # yahan APK daalo
out/                            # patched output (auto)
keystore/fspatch.keystore       # signing key (pass: android, alias: fspatch)
```

---

## Local / Termux par chalana

```bash
pkg update && pkg install -y apktool openjdk-17 python apksigner zipalign

bash fspatch.sh app.apk            # full patch
bash fspatch.sh app.apk check      # sirf report
bash fspatch.sh app.apk literal    # sirf constant patch
bash fspatch.sh app.apk inject     # sirf hook inject
```

Output: `patched-app.apk` (signed, install ready)
