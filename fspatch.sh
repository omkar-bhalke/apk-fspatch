#!/usr/bin/env bash
# ============================================================================
#  FSPATCH v1.1  —  FLAG_SECURE UNIVERSAL PATCHER
#  Kisi bhi APK par kaam karta hai (app-specific nahi, pattern based).
#  Resources ko touch nahi karta - sirf DEX/smali patch karta hai, isliye
#  resource-build wale 90% failures avoid ho jaate hain.
#
#  Usage:
#     bash fspatch.sh app.apk            # full patch (literal + inject) -> signed APK
#     bash fspatch.sh app.apk check      # DRY RUN: sirf batao kitne hits, kuch na badlo
#     bash fspatch.sh app.apk literal    # sirf constant/flag patch
#     bash fspatch.sh app.apk inject     # sirf Activity onCreate/onResume hook
#
#  Output:  patched-<name>.apk   (signed v1+v2+v3, install ready)
#
#  Termux setup (ek hi baar):
#     pkg update && pkg install -y apktool openjdk-17 python apksigner zipalign
# ============================================================================
set -u

VERSION="1.1"
APK="${1:-}"
MODE="${2:-both}"

c_i() { printf '\033[36m[*]\033[0m %s\n' "$*"; }
c_ok() { printf '\033[32m[+]\033[0m %s\n' "$*"; }
c_w() { printf '\033[33m[!]\033[0m %s\n' "$*"; }
c_e() { printf '\033[31m[x]\033[0m %s\n' "$*"; }

if [ -z "$APK" ]; then
  printf 'Usage: bash fspatch.sh <app.apk> [both|check|literal|inject]\n'; exit 1
fi
[ -f "$APK" ] || { c_e "APK nahi mila: $APK"; exit 1; }

for t in java python3 apktool unzip zip keytool; do
  command -v "$t" >/dev/null 2>&1 || { c_e "Missing: $t   →  pkg install $t"; exit 1; }
done
command -v apksigner >/dev/null 2>&1 || { c_e "Missing: apksigner   →  pkg install apksigner"; exit 1; }

BASE="$(basename "$APK" .apk)"
WORK="$(pwd)/.fsp/$BASE"
DEC="$WORK/dec"
OUT_APK="$(pwd)/patched-$BASE.apk"

rm -rf "$WORK"; mkdir -p "$WORK"

# ---------------------------------------------------------------- 1. decode
c_i "[1/6] APK khol raha hoon (dex only mode - fast)..."
if ! apktool d -r -f -o "$DEC" "$APK" >"$WORK/decode.log" 2>&1; then
  c_w "Normal decode fail - full decode try kar raha hoon..."
  rm -rf "$DEC"
  if ! apktool d -f -o "$DEC" "$APK" >"$WORK/decode.log" 2>&1; then
    c_e "APK hi nahi khul raha. Log: $WORK/decode.log"; tail -n 12 "$WORK/decode.log"; exit 1
  fi
fi
SMALI_N=$(find "$DEC" -name '*.smali' 2>/dev/null | wc -l)
c_ok "Khul gaya: $SMALI_N smali files"

# ---------------------------------------------------------------- 2. packer
PK=""
for p in libjiagu libshell libDexHelper libmobisec libnesec libtup libkwscmm libSecShell libexecmain; do
  unzip -l "$APK" 2>/dev/null | grep -q "$p" && PK="$PK $p"
done
if [ -n "$PK" ]; then
  c_w "PACKED APK:$PK"
  c_w "Asli code runtime par decrypt hota hai - smali patch kaam nahi karega."
  c_w "Aise app ke liye LSPatch + FLAG_SECURE remover module hi option hai."
fi
if [ "$SMALI_N" -lt 300 ]; then
  c_w "Sirf $SMALI_N smali files - app packed/obfuscated ho sakti hai."
fi

# ---------------------------------------------------------------- 3. patch
c_i "[2/6] Patch engine (mode: $MODE)"
DRY=0; [ "$MODE" = "check" ] && DRY=1

PYOUT=$(python3 - "$DEC" "$MODE" "$DRY" <<'PY'
import os, re, sys

dec, mode, dry = sys.argv[1], sys.argv[2], sys.argv[3] == '1'
FLAG = 0x2000
CTX  = 6                       # kitni door tak window call ho to ise flag maane

HINT   = ('Landroid/view/Window;', 'Landroid/view/WindowManager')
const_r = re.compile(r'^(\s*)const(?:/16)?\s+(v\d+|p\d+)\s*,\s*(0x[0-9a-fA-F]+|-?\d+)\s*$')
sget_r  = re.compile(r'^(\s*)sget\s+(v\d+|p\d+)\s*,\s*Landroid/view/WindowManager\$LayoutParams;->FLAG_SECURE:I\s*$')
sec_r   = re.compile(r'^(\s*)invoke-(?:virtual|direct)\s*\{[^}]*\},\s*Landroid/view/Window;->setSecure\(Z\)V\s*$')

KEEP = ('Landroid/app/Activity;', 'Landroid/app/ListActivity;', 'Landroid/app/TabActivity;',
        'Landroid/app/ExpandableListActivity;', 'Landroid/app/PreferenceActivity;',
        'Landroidx/appcompat/app/AppCompatActivity;', 'Landroidx/fragment/app/FragmentActivity;',
        'Landroidx/activity/ComponentActivity;', 'Landroidx/activity/AppCompatActivity;',
        'Landroid/support/v7/app/AppCompatActivity;', 'Landroid/support/v4/app/FragmentActivity;')

stat = {'lit': 0, 'fld': 0, 'sec': 0, 'inj': 0, 'skipreg': 0}
touched = []

def pint(s):
    neg = s.startswith('-')
    if neg: s = s[1:]
    v = int(s, 16) if s.lower().startswith('0x') else int(s, 10)
    return -v if neg else v

def activity_like(lines):
    sup = ''
    for ln in lines:
        if ln.startswith('.super'):
            m = re.search(r'(L[\w/$]+;)', ln)
            if m: sup = m.group(1); break
    if not sup: return False
    if sup in KEEP: return True
    s = sup.strip('L;').split('/')[-1]
    return s.endswith('Activity') or s.endswith('ActivityBase') or s.endswith('AppActivity')

def do_patch(path, lines):
    dirty = False
    hints = [i for i, l in enumerate(lines) if any(h in l for h in HINT)]

    if mode in ('both', 'literal', 'check'):
        for i, ln in enumerate(lines):
            m = const_r.match(ln)
            if m and hints:
                try: val = pint(m.group(3))
                except ValueError: val = -1
                if val >= 0 and (val & FLAG):
                    if any(abs(h - i) <= CTX for h in hints):
                        lines[i] = '%sconst/16 %s, 0x%x' % (m.group(1), m.group(2), val & ~FLAG)
                        stat['lit'] += 1; dirty = True
                        continue
            m = sget_r.match(ln)
            if m:
                lines[i] = '%sconst/16 %s, 0x0' % (m.group(1), m.group(2))
                stat['fld'] += 1; dirty = True
                continue
            m = sec_r.match(ln)
            if m:
                lines[i] = '%s# [fspatch] Window.setSecure(Z) hataya' % m.group(1)
                stat['sec'] += 1; dirty = True

    if mode in ('both', 'inject', 'check') and activity_like(lines):
        out, i = [], 0
        while i < len(lines):
            ln = lines[i]
            if not ln.startswith('.method'):
                out.append(ln); i += 1; continue
            j = i + 1
            while j < len(lines) and not lines[j].startswith('.end method'):
                j += 1
            block = lines[i:j + 1]
            is_static = ' static ' in (ln.split('(')[0] + ' ')
            target = ('onCreate(Landroid/os/Bundle;)V' in ln) or ('onResume()V' in ln)
            if target and not is_static:
                loc_i = nloc = None
                regs = False
                for k, b in enumerate(block):
                    if re.match(r'^\s*\.locals\s+\d+\s*$', b):
                        loc_i, nloc = k, int(re.search(r'\d+', b).group())
                    if re.match(r'^\s*\.registers\s+\d+\s*$', b):
                        regs = True
                sup = None
                for k, b in enumerate(block):
                    if re.match(r'^\s*invoke-super(?:/range)?\s*\{.*\},\s*\S+->(?:onCreate|onResume)\(', b):
                        sup = k
                if regs:
                    stat['skipreg'] += 1
                elif None not in (loc_i, nloc, sup):
                    nb = block[:sup + 1]
                    nb += ['', '    # >>> fspatch: FLAG_SECURE clear >>>',
                           '    invoke-virtual {p0}, Landroid/app/Activity;->getWindow()Landroid/view/Window;',
                           '    move-result-object v%d' % nloc,
                           '    const/16 v%d, 0x2000' % (nloc + 1),
                           '    invoke-virtual {v%d, v%d}, Landroid/view/Window;->clearFlags(I)V' % (nloc, nloc + 1),
                           '    # <<< fspatch <<<']
                    nb += block[sup + 1:]
                    nb[loc_i] = re.sub(r'\.locals\s+\d+', '.locals %d' % (nloc + 2), nb[loc_i])
                    block = nb
                    stat['inj'] += 1; dirty = True
            out += block
            i = j + 1
        lines = out
    return lines, dirty

for root, _, files in os.walk(dec):
    for fn in files:
        if not fn.endswith('.smali'): continue
        p = os.path.join(root, fn)
        try:
            with open(p, encoding='utf-8', errors='surrogateescape') as f:
                txt = f.read()
        except Exception:
            continue
        if mode == 'inject':
            if 'invoke-super' not in txt: continue
        elif mode in ('both', 'check'):
            if not any(x in txt for x in ('0x2000', 'FLAG_SECURE', 'setSecure', 'invoke-super')): continue
        elif mode == 'literal':
            if not any(x in txt for x in ('0x2000', 'FLAG_SECURE', 'setSecure')): continue
        lines = txt.split('\n')
        new, dirty = do_patch(p, lines)
        if dirty:
            touched.append(os.path.relpath(p, dec))
            if not dry:
                with open(p, 'w', encoding='utf-8', errors='surrogateescape') as f:
                    f.write('\n'.join(new))

for k, v in stat.items():
    print('%s=%d' % (k.upper(), v))
print('FILES=%d' % len(touched))
for t in touched[:12]:
    print('  . %s' % t)
if len(touched) > 12:
    print('  . ... +%d more' % (len(touched) - 12))
PY
)

echo "$PYOUT" | sed 's/^/    /'
g() { echo "$PYOUT" | sed -n "s/^$1=//p"; }
LIT=$(g LIT); INJ=$(g INJ); FLD=$(g FLD); SEC=$(g SEC); TOT=$(( ${LIT:-0} + ${INJ:-0} + ${FLD:-0} + ${SEC:-0} ))

if [ "$MODE" = "check" ]; then
  echo
  c_ok "DRY RUN khatam - kuch change nahi kiya."
  c_i "Literal: ${LIT:-0} | FlagField: ${FLD:-0} | setSecure: ${SEC:-0} | Injection: ${INJ:-0}"
  exit 0
fi

if [ "$TOT" -eq 0 ]; then
  c_w "0 hits - is APK me FLAG_SECURE Java/smali side pe nahi mila."
  c_w "Matlab: native .so se block ho raha hai, ya packed APK hai, ya custom tarika."
  c_w "Iske liye LSPatch + FLAG_SECURE remover module route lena padega."
  exit 2
fi
c_ok "Patch laga: literal=${LIT:-0} field=${FLD:-0} setSecure=${SEC:-0} inject=${INJ:-0}"

# ---------------------------------------------------------------- 4. rebuild
c_i "[3/6] DEX rebuild (resources untouched)..."
if ! apktool b "$DEC" -o "$WORK/unsigned.apk" >"$WORK/build.log" 2>&1; then
  c_e "Build fail. Log: $WORK/build.log"; grep -v '^W:' "$WORK/build.log" | tail -n 15; exit 1
fi
c_ok "Build OK: $(du -h "$WORK/unsigned.apk" | cut -f1)"

# ---------------------------------------------------------------- 5. align+sign
c_i "[4/6] zipalign..."
if command -v zipalign >/dev/null 2>&1; then
  if zipalign -p -f 4 "$WORK/unsigned.apk" "$WORK/aligned.apk" >/dev/null 2>&1; then
    SRC="$WORK/aligned.apk"; c_ok "Aligned"
  else SRC="$WORK/unsigned.apk"; c_w "zipalign fail - skip"; fi
else SRC="$WORK/unsigned.apk"; c_w "zipalign nahi hai - skip"; fi

KS="${FSPATCH_KS:-$HOME/.fspatch.keystore}"
if [ ! -f "$KS" ]; then
  c_i "Keystore bana raha hoon (ek hi baar, phir reuse hoga)..."
  keytool -genkeypair -keystore "$KS" -alias fspatch -keyalg RSA -keysize 2048 -validity 10950 \
    -storepass android -keypass android -dname "CN=FSPatch,O=App,C=IN" >/dev/null 2>&1 \
    || { c_e "keystore banane me fail"; exit 1; }
fi

c_i "[5/6] Signing (v1+v2+v3)..."
apksigner sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
  --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
  --out "$OUT_APK" "$SRC" >"$WORK/sign.log" 2>&1 \
  || { c_e "Sign fail:"; cat "$WORK/sign.log"; exit 1; }

c_i "[6/6] Verify..."
apksigner verify --print-certs "$OUT_APK" 2>&1 | head -2 | sed 's/^/    /'
echo
c_ok "TAYAAR: $OUT_APK  ($(du -h "$OUT_APK" | cut -f1))"
echo
c_i "Install:  adb install -r \"$OUT_APK\""
c_i "Phone se: file manager me APK kholo → install"
c_w "Signature badla hai - pehle wala app uninstall karna padega (ya MT Manager se replace)."
c_w "Data bachana hai / app signature check karti hai? → LSPatch route (repack nahi)."
