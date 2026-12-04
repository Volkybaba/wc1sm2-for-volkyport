#!/bin/bash
# Wing Commander I SM2 - DarkOS (RG353V) - v2
# Orijinal DOS SM2.EXE ile calisir.
# v2: Bir kereye mahsus duzeltme baslaticiya tasindi — oyun dosyalari ORIJINAL kalir.
#      Ilk acilista SM2.EXE kopya koruma yamasi uygulanir; sonrakilerde atlanir.

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source $controlfolder/control.txt
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"
get_controls

GAMEDIR="/$directory/ports/wc1sm2dos"
cd "$GAMEDIR" || exit 1

# Log dosyasini EN BASTA olustur
LOGFILE="$GAMEDIR/log.txt"
echo "=== Wing Commander I SM2 v2 - $(date) ===" > "$LOGFILE"
echo "GAMEDIR: $GAMEDIR" >> "$LOGFILE"
echo "CFW: $CFW_NAME" >> "$LOGFILE"
echo "directory: $directory" >> "$LOGFILE"

# --- Bir kereye mahsus duzeltme (orijinal oyun dosyalari korunur) ---
# SM2.EXE kopya koruma yamasi: dosya 0x4A38F E8 81 FE -> B8 01 00 (soru cikmaz).
# Kok + GAMEDAT kopyalarinin ikisi de yamalanir. Zaten yamaliysa dokunulmaz.
python3 - "$GAMEDIR" >> "$LOGFILE" 2>&1 << 'PYEOF'
import os, sys
GAMEDIR = sys.argv[1]

def patch_exe(path, offset, orig_b, new_b):
    if not os.path.isfile(path):
        print("Yok, atlaniyor:", path)
        return
    with open(path, 'rb') as f:
        d = bytearray(f.read())
    if len(d) < offset + len(new_b):
        print("Kisa dosya, atlaniyor:", path)
        return
    cur = bytes(d[offset:offset+len(orig_b)])
    if cur == new_b:
        print("Zaten yamali:", path)
        return
    if cur != orig_b:
        print("Beklenmeyen icerik, dokunulmuyor:", path, cur.hex())
        return
    bak = path + '.orig'
    if not os.path.exists(bak):
        with open(bak, 'wb') as f:
            f.write(bytes(d))
        print("Yedek alindi:", bak)
    d[offset:offset+len(new_b)] = new_b
    with open(path, 'wb') as f:
        f.write(bytes(d))
    print("Yama uygulandi:", path)

for exe in (GAMEDIR + '/SM2.EXE', GAMEDIR + '/GAMEDAT/SM2.EXE'):
    patch_exe(exe, 0x4A38F, b'\xe8\x81\xfe', b'\xb8\x01\x00')
PYEOF

# Izinler
# Volky Klavye ismi+callsign+istatistik+tarih: isim.txt ve callsign.txt varsa pilot ismini, tum puan/madalya/rozetleri ve sefer tarihini kayit dosyasina yaz.
ISIM_FILE="/$directory/ports/vkklavye/isim.txt"
CALLSIGN_FILE="/$directory/ports/vkklavye/callsign.txt"
python3 - "$ISIM_FILE" "$CALLSIGN_FILE" "$GAMEDIR/GAMEDAT/CRUSADE.WLD" >> "$LOGFILE" 2>&1 << 'PYEOF'
import os, sys, struct
isim_f, cs_f, save_p = sys.argv[1], sys.argv[2], sys.argv[3]
def oku(yol):
    try:
        t = open(yol).read().strip()
    except Exception:
        return ''
    if not t or len(t) > 12 or not all(32 <= ord(c) < 127 for c in t):
        return ''
    return t
isim = oku(isim_f)
if not isim:
    print('Isim yok/gecersiz, atlaniyor'); sys.exit(0)
callsign = oku(cs_f) or isim
SIZE = 828*8
if os.path.isfile(save_p):
    d = bytearray(open(save_p,'rb').read())
    if len(d) != SIZE:
        d = bytearray(SIZE); fresh = True
    else:
        fresh = (d[0*828+17] != 1)
else:
    d = bytearray(SIZE); fresh = True
def put(o, t, n):
    b = t.encode('ascii')[:n-1]
    d[o:o+n] = b + b'\x00'*(n-len(b))
def put16(o, v):
    d[o:o+2] = struct.pack('<h', v)
base = 0*828
d[base+0:base+13] = (isim.encode('ascii')[:12] + b'\x00'*13)[:13]
put(base+322, isim, 14); put(base+336, callsign, 14)
d[base+17] = 1
if fresh:
    d[base+381] = 0
    d[base+382] = 0
    d[base+426] = 2
    d[base+364:base+369] = bytes([3, 3, 3, 1, 1])
    d[base+369:base+381] = bytes([0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
# pilot istatistikleri (jump pilot)
put16(base+352, 4)   # rutbe: LT. COL.
put16(base+354, 99)  # gorev sayisi
put16(base+356, 999) # dusman oldurme
put16(base+420, 9999)  # promotionScore
put16(base+422, 9999)  # missionScore
put16(base+424, 9999)  # seriesScore
# sefer tarihi (99 gorev sonrasi, 2655 sonu)
put16(base+412, 300)   # currentDate gun
put16(base+414, 2655)  # currentDate yil (dateline 2655.300)
put16(base+416, 196)   # elapsedDate gun
put16(base+418, 1)     # elapsedDate yil
open(save_p,'wb').write(bytes(d))
print('Isim+istatistik+tarih yazildi:', isim, '/', callsign, '->', save_p)
PYEOF

$ESUDO chmod 666 /dev/tty0 2>/dev/null
$ESUDO chmod 666 /dev/uinput 2>/dev/null
timidity -c /etc/timidity/freepats.cfg -iA -j

# Emulator pakete dahil: wc1sm2dos/dosbox/dosbox + wc1sm2dos/lib/* (kurulum gerekmez).
# Paketteki yoksa sistemdekine duser.
EMU_BIN=""
if [ -x "$GAMEDIR/dosbox/dosbox" ]; then
  EMU_BIN="$GAMEDIR/dosbox/dosbox"
  export LD_LIBRARY_PATH="$GAMEDIR/lib:$LD_LIBRARY_PATH"
elif command -v dosbox >/dev/null 2>&1; then
  EMU_BIN="$(command -v dosbox)"
elif [ -x /usr/bin/dosbox ]; then
  EMU_BIN="/usr/bin/dosbox"
elif [ -x /usr/games/dosbox ]; then
  EMU_BIN="/usr/games/dosbox"
elif [ -x /usr/local/bin/dosbox ]; then
  EMU_BIN="/usr/local/bin/dosbox"
fi

if [ -z "$EMU_BIN" ]; then
  echo "HATA: Emulator bulunamadı!" | tee -a "$LOGFILE"
  echo "Lütfen su komutu calistir: sudo apt update && sudo apt install -y dosbox" | tee -a "$LOGFILE"
  sleep 4
  exit 1
fi

echo "Emulator bulundu: $EMU_BIN" >> "$LOGFILE"

# ayar dosyasi var mi kontrol et
if [ ! -f "$GAMEDIR/dosbox.conf" ]; then
  echo "HATA: dosbox.conf bulunamadi!" | tee -a "$LOGFILE"
  sleep 3
  exit 1
fi

# gptokeyb baslat
$GPTOKEYB "dosbox" -c "$GAMEDIR/wc2dos.gptk" &
echo "gptokeyb baslatildi" >> "$LOGFILE"

# Oyunu calistir
echo "Emulator baslatiliyor..." >> "$LOGFILE"
$EMU_BIN -conf "$GAMEDIR/dosbox.conf" -exit 2>&1 | tee -a "$LOGFILE"

# Temizlik
$ESUDO kill -9 $(pidof gptokeyb) 2>/dev/null
$ESUDO systemctl restart oga_events & >/dev/null 2>&1
printf "\033c" >> /dev/tty0

echo "=== Bitti - $(date) ===" >> "$LOGFILE"
