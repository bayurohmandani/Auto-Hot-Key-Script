#Requires AutoHotkey v2.0
#SingleInstance Force
; === KONFIGURASI ===
iniDir  := "C:\ahk"
iniFile := "C:\ahk\counter.ini"
count   := 0
history := []
LoadData()
; === GUI (Always On Top, Glass, Compact, Resizeable) ===
g := Gui("+AlwaysOnTop +Resize +MinSize220x190 -MaximizeBox", "Counter Paket")
g.BackColor := "181E29"
g.SetFont("s9 cE2E8F0", "Segoe UI")
txtStatus := g.AddText("x10 y6 w200 h18 c34D399", "● AKTIF (F7)   |   F1 Help")
txtStatus.OnEvent("Click", (*) => ToggleSuspend())
txtCount := g.AddText("x10 y26 w200 h52 Center cFFFFFF", "0")
txtCount.SetFont("s32 bold", "Segoe UI")
txtTotal := g.AddText("x10 y80 w200 h20 Center c38BDF8", "Total: 0 / 0")
txtTotal.SetFont("s10 bold", "Segoe UI")
edtHist := g.AddEdit("x10 y104 w200 h48 ReadOnly Multi VScroll -WantReturn -TabStop Background232C3D cE2E8F0")
btnSave  := g.AddButton("x10 y158 w96 h26 -TabStop", "Save ()")
btnReset := g.AddButton("x114 y158 w96 h26 -TabStop", "Reset (F5)")
btnSave.OnEvent("Click", () => SavePaket())
btnReset.OnEvent("Click", (*) => ResetAll())
g.OnEvent("Size", OnResize)
g.OnEvent("Close", (*) => ExitApp())
g.Show("w220 h194")
WinSetTransparent(225, g.Hwnd) ; efek glass
UpdateUI()
; === HOTKEYS ===
#SuspendExempt True
F7::ToggleSuspend()
F1::ShowHelp()
^q::ExitApp()
#SuspendExempt False
~Enter::
~NumpadEnter:: {
if WinActive("ahk_class #32770 ahk_pid " ProcessExist())
return
Tambah()
}
=::
NumpadAdd::Tambah()
-::
NumpadSub::Kurang()
F10::
F11::
F12::
NumpadMult::SavePaket()
F5::ResetAll()
; === FUNGSI UTAMA ===
Tambah() {
global count
count += 1
SaveData(), UpdateUI()
}
Kurang() {
global count
if (count > 0)
count -= 1, SaveData(), UpdateUI()
}
SavePaket() {
global count, history
if (count <= 0)
return
history.InsertAt(1, count) ; data terbaru di kiri atas
count := 0
SaveData(), UpdateUI()
}
ResetAll() {
global count, history
if MsgBox("Reset semua counter & " iniFile " ke 0?", "Konfirmasi Reset", "YesNo Icon! 262144") = "Yes" {
count := 0, history := []
SaveData(), UpdateUI()
}
}
ToggleSuspend() {
Suspend(-1), UpdateUI()
}
ShowHelp() {
MsgBox(
"Enter / = / Numpad+ : Counter +1 (Enter tetap terkirim)n" . "- / Numpad-         : Counter -1n"
. "F10-F12 / Numpad*   : Simpan paket & reset 0n" . "F5                  : Reset semua + counter.inin"
. "F7                  : Suspend / Aktifn" . "F1                  : Bantuan inin"
. "Ctrl + Q            : Keluar",
"Shortcut Counter", "Iconi 262144"
)
}
; === SIMPAN / MUAT INI & UPDATE GUI ===
LoadData() {
global count, history
if !FileExist(iniFile)
return
count := Integer(IniRead(iniFile, "Counter", "Current", "0"))
raw := IniRead(iniFile, "Counter", "History", "")
for item in StrSplit(raw, ",")
if (Trim(item) != "")
history.Push(Integer(Trim(item)))
}
SaveData() {
if !DirExist(iniDir)
DirCreate(iniDir)
IniWrite(count, iniFile, "Counter", "Current")
IniWrite(Join(history, ","), iniFile, "Counter", "History")
}
UpdateUI() {
sum := 0
for v in history
sum += v
txtCount.Value := count
txtTotal.Value := "Total: " sum " / " history.Length
edtHist.Value  := history.Length ? Join(history, " < ") : "-"
txtStatus.Value := A_IsSuspended ? "⏸ SUSPEND (F7)  |  F1 Help" : "● AKTIF (F7)    |  F1 Help"
txtStatus.SetFont(A_IsSuspended ? "cF59E0B" : "c34D399")
}
OnResize(guiObj, minMax, w, h) {
if (minMax = -1)
return
iw := w - 20, btnY := h - 36, half := (iw - 8) // 2
txtStatus.Move(10, 6, iw)
txtCount.Move(10, 26, iw)
txtTotal.Move(10, 80, iw)
edtHist.Move(10, 104, iw, Max(40, btnY - 112))
btnSave.Move(10, btnY, half, 26)
btnReset.Move(18 + half, btnY, iw - half - 8, 26)
}
Join(arr, sep) {
s := ""
for i, v in arr
s .= (i > 1 ? sep : "") v
return s
}