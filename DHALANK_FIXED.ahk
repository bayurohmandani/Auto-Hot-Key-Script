#Requires AutoHotkey v2.0
#SingleInstance Force
SetTitleMatchMode 2 ; Mengaktifkan pencarian judul jendela yang lebih fleksibel

; ==============================================================================
; GLOBAL VARIABLES & PERSISTENCE CONFIG
; ==============================================================================
global LocalDir       := "C:\AHKv2"
global HasilINI       := LocalDir "\hasil.ini"
global tanggalAktif   := FormatTime(, "yyyyMMdd")
global JUMLAHPRINT := 2

global profile        := "r8"
global global_buffer  := ""
global tercetak       := 0
global teks           := ""
global teks2          := ""
global jumlahAL       := 0
global bijian         := 0
global hasilAkhir     := 0
global hasilAkhir2    := 0
global readyforprint  := 0
global isBusy         := false ; Pengaman agar hotkey tidak bertabrakan / macet

; Batas waktu pengamanan (milidetik / detik)
global SAVE_TIMEOUT_MS  := 30000 ; Maksimal tunggu Save 30 detik
global AL_TIMEOUT_MS    := 10000 ; Maksimal tunggu Nomor AL muncul 10 detik
global PRINT_TIMEOUT_MS := 10000 ; Maksimal tunggu Print / ProgressForm 10 detik (sesuai batas aman)
global WIN_TIMEOUT_SEC  := 5     ; Timeout default WinWaitActive umum

; Variabel Kontrol (Akan diisi oleh BuildVarsFromPrefix)
global semarProcess := "", classSemarClient := "", SemarMsgBox := "", fieldScanningCode := ""
global fieldToBranch := "", buttonSave := "", buttonPrint := "", buttonAudit := ""
global statusSituation := "", buttonNew := "", fieldNumberAL := "", fieldWarehouse := ""
global fieldDate := "", fieldEmployee := "", fieldMemo := "", fieldSearch := "", workerIdentity := ""

; Variabel GUI Pemilihan Profil & Auto-Detection
global profiles := ["r7", "r8", "r11", "r11b", "r12"]
global profileHashes := Map(
    "r7",   "13965fa_r7_ad",
    "r8",   "13965fa_r8_ad",
    "r11",  "141b42a_r11_ad",
    "r11b", "13965fa_r11_ad",
    "r12",  "13965fa_r12_ad"
)
global detectedClass  := ""
global detectedPrefix := ""
global GuiA           := 0
global Dropdown       := 0
global BtnLanjut      := 0

; Referensi UI Mini Overlay (Tema Light)
global hudGui      := 0
global hudTerlihat := false
global hudW := 216, hudH := 85
global lblTotal := 0, lblAL := 0, lblLastAL := 0, lblStatus := 0

MuatHasilPersisten()
BangunMiniHUD()
SetTimer(PantauHUD, 250)

; ==============================================================================
; SAFE INI HELPERS (ANTI-CRASH JIKA INI RUSAK / GAGAL TULIS)
; ==============================================================================
PastikanFolderLokal() {
    global LocalDir
    try {
        if !DirExist(LocalDir)
            DirCreate(LocalDir)
        return DirExist(LocalDir) != ""
    } catch {
        return false
    }
}

SafeIniReadStr(filePath, section, key, defaultVal := "") {
    try {
        val := IniRead(filePath, section, key, defaultVal)
        return val
    } catch {
        return defaultVal
    }
}

SafeIniReadInt(filePath, section, key, defaultVal := 0) {
    try {
        raw := Trim(IniRead(filePath, section, key, String(defaultVal)))
        if (raw != "" && IsInteger(raw))
            return Integer(raw)
        return defaultVal
    } catch {
        return defaultVal
    }
}

SafeIniWrite(value, filePath, section, key) {
    if !PastikanFolderLokal()
        return false
    try {
        IniWrite(value, filePath, section, key)
        return true
    } catch {
        return false
    }
}

; ==============================================================================
; PERSISTENCE & DAILY RESET (C:\AHKv2\hasil.ini)
; ==============================================================================
MuatHasilPersisten() {
    global HasilINI, tanggalAktif
    global hasilAkhir, hasilAkhir2, jumlahAL, teks, teks2, bijian

    PastikanFolderLokal()

    tglSekarang  := FormatTime(, "yyyyMMdd")
    tglTersimpan := Trim(SafeIniReadStr(HasilINI, "Meta", "Tanggal", ""))

    if (tglTersimpan != "" && tglTersimpan != tglSekarang) {
        ResetHasilHarian(tglSekarang)
        return
    }

    tanggalAktif := tglSekarang
    if (tglTersimpan = "")
        SafeIniWrite(tanggalAktif, HasilINI, "Meta", "Tanggal")

    hasilAkhir  := SafeIniReadInt(HasilINI, "Statistik", "HasilAkhir", 0)
    hasilAkhir2 := SafeIniReadInt(HasilINI, "Statistik", "HasilAkhir2", 0)
    jumlahAL    := SafeIniReadInt(HasilINI, "Statistik", "JumlahAL", 0)
    teks        := SafeIniReadStr(HasilINI, "Statistik", "Teks", "")
    teks2       := SafeIniReadStr(HasilINI, "Statistik", "Teks2", "")
    bijian      := 0
}

SimpanHasilPersisten() {
    global HasilINI, tanggalAktif
    global hasilAkhir, hasilAkhir2, jumlahAL, teks, teks2

    tglSekarang := FormatTime(, "yyyyMMdd")
    if (tanggalAktif != tglSekarang) {
        ResetHasilHarian(tglSekarang)
        return
    }

    ok := true
    ok := SafeIniWrite(tanggalAktif, HasilINI, "Meta", "Tanggal") && ok
    ok := SafeIniWrite(hasilAkhir,   HasilINI, "Statistik", "HasilAkhir") && ok
    ok := SafeIniWrite(hasilAkhir2,  HasilINI, "Statistik", "HasilAkhir2") && ok
    ok := SafeIniWrite(jumlahAL,     HasilINI, "Statistik", "JumlahAL") && ok
    ok := SafeIniWrite(teks,         HasilINI, "Statistik", "Teks") && ok
    ok := SafeIniWrite(teks2,        HasilINI, "Statistik", "Teks2") && ok

    if !ok {
        ToolTip("Peringatan: Gagal menulis ke hasil.ini (counter tetap berjalan di memori).", 10, 10)
        SetTimer(() => ToolTip(), -2500)
    }
}

ResetHasilHarian(tglBaru) {
    global HasilINI, tanggalAktif
    global hasilAkhir, hasilAkhir2, jumlahAL, teks, teks2, bijian

    tanggalAktif := tglBaru
    hasilAkhir   := 0
    hasilAkhir2  := 0
    jumlahAL     := 0
    bijian       := 0
    teks         := ""
    teks2        := ""

    SafeIniWrite(tanggalAktif, HasilINI, "Meta", "Tanggal")
    SafeIniWrite(0,            HasilINI, "Statistik", "HasilAkhir")
    SafeIniWrite(0,            HasilINI, "Statistik", "HasilAkhir2")
    SafeIniWrite(0,            HasilINI, "Statistik", "JumlahAL")
    SafeIniWrite("",           HasilINI, "Statistik", "Teks")
    SafeIniWrite("",           HasilINI, "Statistik", "Teks2")

    UpdateHUD()
}

; ==============================================================================
; MINI UI OVERLAY TEMA LIGHT
; ==============================================================================
BangunMiniHUD() {
    global hudGui, hudW, hudH, lblTotal, lblAL, lblLastAL, lblStatus, teks

    hudGui := Gui("-Caption +ToolWindow +AlwaysOnTop +Border", "SemarHUD")
    hudGui.BackColor := "F8FAFC"
    hudGui.MarginX := 8
    hudGui.MarginY := 6

    hdr := hudGui.Add("Text", "x8 y6 w130 h16 c0F172A BackgroundTrans", "OP-SCANNER")
    hdr.SetFont("s8 Bold", "Segoe UI")
    hdr.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    lblStatus := hudGui.Add("Text", "x142 y6 w66 h16 Right c15803D BackgroundTrans", "AKTIF")
    lblStatus.SetFont("s8 Bold", "Segoe UI")
    lblStatus.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    lblTotal := hudGui.Add("Text", "x8 y24 w118 h22 c0F172A BackgroundTrans", "PCS: 0")
    lblTotal.SetFont("s11 Bold", "Segoe UI")
    lblTotal.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    lblAL := hudGui.Add("Text", "x126 y26 w82 h20 Right cB45309 BackgroundTrans", "AL: 0")
    lblAL.SetFont("s10 Bold", "Segoe UI")
    lblAL.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    alInfo := (teks != "") ? teks : "-"
    lblLastAL := hudGui.Add("Text", "x8 y48 w200 h15 c475569 BackgroundTrans", "Last: " alInfo)
    lblLastAL.SetFont("s8", "Segoe UI")
    lblLastAL.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    foot := hudGui.Add("Text", "x8 y65 w200 h14 Right c64748B BackgroundTrans", "Automation by IG: @bayurohmand ♥")
    foot.SetFont("s7 Italic", "Segoe UI")
    foot.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    UpdateHUD()
}

UpdateHUD() {
    global hudGui, lblTotal, lblAL, lblLastAL, lblStatus
    global hasilAkhir, jumlahAL, teks

    if !IsObject(hudGui)
        return

    try {
        lblTotal.Value  := "PCS: " hasilAkhir
        lblAL.Value     := "AL: " jumlahAL
        lblLastAL.Value := "Last: " (teks != "" ? teks : "-")

        if A_IsSuspended {
            lblStatus.Value := "JEDA"
            lblStatus.SetFont("cDC2626")
        } else {
            lblStatus.Value := "AKTIF"
            lblStatus.SetFont("c15803D")
        }
    }
}

PantauHUD() {
    global hudGui, hudTerlihat, hudW, hudH, tanggalAktif, classSemarClient

    tglSekarang := FormatTime(, "yyyyMMdd")
    if (tanggalAktif != tglSekarang) {
        ResetHasilHarian(tglSekarang)
    }

    if !IsObject(hudGui)
        return

    aktifSemar := (classSemarClient != "" && WinActive(classSemarClient)) || WinActive("ahk_exe SemarClient.exe")

    try {
        if aktifSemar {
            if !hudTerlihat {
                xPos := A_ScreenWidth - hudW - 3
                yPos := 63
                hudGui.Show("NoActivate x" xPos " y" yPos " w" hudW " h" hudH)
                hudTerlihat := true
            }
        } else {
            if hudTerlihat {
                hudGui.Hide()
                hudTerlihat := false
            }
        }
    }
}

; ==============================================================================
; PERINGATAN (TEMA LIGHT)
; ==============================================================================
CustomTrayTip(title, message, duration := 3000) {
    try {
        trayGui := Gui("-Caption +AlwaysOnTop +ToolWindow +Border")
        trayGui.BackColor := "FEF9C3"
        trayGui.SetFont("s11 Bold", "Segoe UI")
        trayGui.Add("Text", "w270 c0F172A BackgroundTrans", title)
        trayGui.SetFont("s10", "Segoe UI")
        trayGui.Add("Text", "w270 c334155 BackgroundTrans", message)

        MonitorGetWorkArea(1, &Left, &Top, &Right, &Bottom)

        trayGui.Show("Hide")
        trayGui.GetPos(,, &Width, &Height)

        PosX := Right - Width - 15
        PosY := Bottom - Height - 105

        trayGui.Show("NA x" PosX " y" PosY)

        SetTimer(() => TutupGuiAman(trayGui), -duration)
    }
}

TutupGuiAman(g) {
    try {
        if IsObject(g)
            g.Destroy()
    }
}

; ==============================================================================
; GUI SELECTION, AUTO-DETECTION & VALIDASI KONTROL (TEMA LIGHT)
; ==============================================================================
DeteksiWindowSemar(&outClass, &outPrefix) {
    outClass  := ""
    outPrefix := ""

    ; Iterasi seluruh window SemarClient.exe agar tidak salah baca dialog/splash screen
    for hwnd in WinGetList("ahk_exe SemarClient.exe") {
        try {
            rawClass := WinGetClass("ahk_id " hwnd)
            if RegExMatch(rawClass, "^WindowsForms10\.Window\.8\.app\.0\.(.+)1$", &m) {
                outClass  := "ahk_class " rawClass
                outPrefix := m[1]
                return true
            }
        }
    }
    return false
}

ValidasiKontrolSemar(&missingList) {
    global classSemarClient, buttonSave, buttonPrint, buttonAudit, buttonNew
    global fieldNumberAL, fieldScanningCode, statusSituation

    missingList := []
    if (classSemarClient = "" || !WinExist(classSemarClient))
        return true ; Semar belum terbuka, lewati validasi kontrol sementara

    try {
        ctrlList := WinGetControls(classSemarClient)
    } catch {
        return false
    }

    ctrlMap := Map()
    for c in ctrlList
        ctrlMap[c] := true

    wajib := Map(
        "buttonSave",        buttonSave,
        "buttonPrint",       buttonPrint,
        "buttonAudit",       buttonAudit,
        "buttonNew",         buttonNew,
        "fieldNumberAL",     fieldNumberAL,
        "fieldScanningCode", fieldScanningCode,
        "statusSituation",   statusSituation
    )

    for nama, classNN in wajib {
        if !ctrlMap.Has(classNN)
            missingList.Push(nama " (" classNN ")")
    }

    return (missingList.Length = 0)
}

GuiA := Gui("+AlwaysOnTop", "Automation for Scanning Operator | @bayurohmand")
GuiA.BackColor := "F8FAFC"
GuiA.SetFont("s11 Bold", "Segoe UI")
GuiA.Add("Text", "Center w260 c0F172A BackgroundTrans", "PILIH VERSI SEMAR CLIENT RUNTIME ENV")
GuiA.SetFont("s11", "Segoe UI")
Dropdown := GuiA.Add("DropDownList", "w210 Choose2", profiles)

; Auto-detect profil dari daftar resmi terlebih dahulu
foundIndex := 0
for idx, p in profiles {
    prefix := profileHashes[p]
    winClass := "ahk_class WindowsForms10.Window.8.app.0." prefix "1"
    if WinExist(winClass) {
        foundIndex := idx
        detectedClass := winClass
        detectedPrefix := prefix
        break
    }
}

; Jika tidak ada class yang cocok dari profil resmi, scan semua window SemarClient.exe
if (foundIndex = 0) {
    if DeteksiWindowSemar(&tmpClass, &tmpPrefix) {
        detectedClass  := tmpClass
        detectedPrefix := tmpPrefix
        ; Cek ulang apakah prefix ternyata cocok dengan salah satu profil
        for idx, p in profiles {
            if (profileHashes[p] = detectedPrefix) {
                foundIndex := idx
                break
            }
        }
    }
}

if (foundIndex > 0) {
    Dropdown.Choose(foundIndex)
}

BtnLanjut := GuiA.Add("Button", "w210 Default", "Lanjut")
BtnLanjut.OnEvent("Click", PilihAplikasi)
GuiA.OnEvent("Close", (*) => ExitApp())

; Footer
GuiA.SetFont("s8.5", "Segoe UI")
GuiA.Add("Text", "Center w260 c64748B BackgroundTrans y+10", "Automation by IG: @bayurohmand ♥")

GuiA.Show()

PilihAplikasi(*) {
    global profile, detectedClass, detectedPrefix, Dropdown, GuiA, classSemarClient

    profile := Dropdown.Text

    if !SetupProfile(profile) {
        if (detectedPrefix = "") {
            DeteksiWindowSemar(&detectedClass, &detectedPrefix)
        }

        if (detectedPrefix = "") {
            MsgBox(
                "Konfigurasi untuk profil '" profile "' belum tersedia dan window SemarClient tidak terdeteksi. Program tidak dapat dijalankan.",
                "Konfigurasi Tidak Ditemukan",
                "Icon!"
            )
            return
        }

        resp := MsgBox(
            "PERINGATAN: Konfigurasi untuk '" profile "' belum tersedia.`n`n"
            . "Window terdeteksi:`n" detectedClass "`n"
            . "Prefix kontrol otomatis:`n" detectedPrefix "`n`n"
            . "Apakah Anda ingin membuat konfigurasi otomatis sekarang?`n"
            . "Catatan: Struktur kontrol bisa berbeda pada versi Semar tertentu.",
            "Konfirmasi Auto-Konfigurasi",
            "YesNo Icon!"
        )

        if (resp != "Yes") {
            return
        }

        BuildVarsFromPrefix(detectedPrefix)
    }

    ; Validasi kontrol jika window SemarClient sudah aktif/terbuka
    if WinExist(classSemarClient) {
        missing := []
        if !ValidasiKontrolSemar(&missing) {
            daftarHilang := ""
            for item in missing
                daftarHilang .= "- " item "`n"

            respVal := MsgBox(
                "PERINGATAN STRUKTUR KONTROL TIDAK COCOK!`n`n"
                . "Profil terpilih: " profile "`n"
                . "Kontrol berikut tidak ditemukan pada jendela SemarClient:`n" daftarHilang "`n"
                . "Hal ini bisa terjadi jika versi Semar berbeda atau menu form transaksi belum dibuka.`n`n"
                . "Tetap lanjutkan? (Pilih No untuk memilih profil lain atau buka form transaksi dulu)",
                "Validasi Kontrol Semar",
                "YesNo Icon!"
            )
            if (respVal != "Yes")
                return
        }
    }

    try GuiA.Destroy()
    PantauHUD()
}

BuildVarsFromPrefix(prefix) {
    global semarProcess, SemarMsgBox, classSemarClient, statusSituation
    global fieldNumberAL, fieldToBranch, fieldWarehouse, fieldDate
    global fieldEmployee, fieldMemo, fieldScanningCode, fieldSearch
    global buttonNew, buttonSave, buttonAudit, buttonPrint

    semarProcess    := "ahk_exe SemarClient.exe"
    SemarMsgBox     := "ahk_class #32770"

    ; Struktur kontrol mengikuti pemetaan versi Semar
    classSemarClient  := "ahk_class WindowsForms10.Window.8.app.0." prefix "1"
    statusSituation   := "WindowsForms10.STATIC.app.0." prefix "13"
    fieldNumberAL     := "WindowsForms10.Window.b.app.0." prefix "19"
    fieldToBranch     := "WindowsForms10.EDIT.app.0." prefix "13"
    fieldWarehouse    := "WindowsForms10.EDIT.app.0." prefix "15"
    fieldDate         := "WindowsForms10.EDIT.app.0." prefix "12"
    fieldEmployee     := "WindowsForms10.EDIT.app.0." prefix "14"
    fieldMemo         := "WindowsForms10.RICHEDIT50W.app.0." prefix "11"
    fieldScanningCode := "WindowsForms10.EDIT.app.0." prefix "16"
    fieldSearch       := "WindowsForms10.EDIT.app.0." prefix "11"
    buttonNew         := "WindowsForms10.BUTTON.app.0." prefix "110"
    buttonSave        := "WindowsForms10.BUTTON.app.0." prefix "19"
    buttonAudit       := "WindowsForms10.BUTTON.app.0." prefix "17"
    buttonPrint       := "WindowsForms10.BUTTON.app.0." prefix "18"
}

SetupProfile(targetProfile := "") {
    global profile, profileHashes

    if (targetProfile != "")
        profile := targetProfile

    if !profileHashes.Has(profile) {
        return false
    }

    prefix := profileHashes[profile]
    BuildVarsFromPrefix(prefix)

    return true
}

; ==============================================================================
; HELPER AMAN UNTUK INTERAKSI KONTROL & PEMBATALAN
; ==============================================================================
BatalManual(judul, pesan) {
    CustomTrayTip(judul, pesan, 6000)
    MsgBox(pesan, judul, "Icon!")
}

KontrolAda(ctrlClassNN, winTarget) {
    try {
        return ControlGetHwnd(ctrlClassNN, winTarget) != 0
    } catch {
        return false
    }
}

; ==============================================================================
; HOTKEYS CABANG & WAREHOUSE (F1 & F2) + FUNGSI TAMBAHAN (F3)
; ==============================================================================
$F1:: hewer("Semarang The", "Perhiasan", "{F1}")
$F2:: hewer("Semarang The", "Pesanan", "{F2}")
$F3:: fungsiTambahan()

hewer(cabang, werhos, salah) {
    global fieldToBranch, fieldWarehouse
    try {
        fokus := ControlGetClassNN(ControlGetFocus("A"))
        if (fokus = fieldToBranch) {
            SendInput cabang "{Tab}" werhos "{Tab}"
        } else if (fokus = fieldWarehouse) {
            SendInput werhos "{Tab}"
        } else {
            Send(salah)
        }
    } catch {
        Send(salah)
    }
}

fungsiTambahan() {
    memo := "RETUR TUTUP TOKO - THE END :-("
    Loop 4 {
        if GetKeyState("Esc", "P")
            return
        SendInput("{Tab}")
        Sleep(100)
    }
    SendText(memo)
    Sleep(100)
    SendInput("{Tab}")
    Sleep(100)
}

; ==============================================================================
; AUDITING
; ==============================================================================
NumpadIns:: {
    global isBusy, classSemarClient
    if isBusy
        return

    isBusy := true
    try {
        if Auditing(false, true) {
            Sleep 50
            if WinActive(classSemarClient)
                MouseClick("left", 48, 142)
        }
    } finally {
        isBusy := false
    }
}

Auditing(jalankanTambahan := false, autoNew := true) {
    global classSemarClient, buttonAudit, SemarMsgBox, semarProcess
    global statusSituation, buttonNew, fieldScanningCode

    if (classSemarClient = "" || !WinExist(classSemarClient))
        return false

    if !KontrolAda(buttonAudit, classSemarClient) {
        BatalManual("Audit Dibatalkan", "Tombol Audit tidak ditemukan pada window SemarClient.`nSilakan lanjutkan secara MANUAL.")
        return false
    }

    try {
        ControlClick(buttonAudit, classSemarClient)
    } catch {
        return false
    }

    ; Tunggu dialog konfirmasi maksimal 10 detik
    if WinWaitActive("Confirm Message", , 10) {
        Sleep 100
        try ControlClick("Button1", "Confirm Message")
        ; Hanya kirim Space jika dialog konfirmasi ternyata masih belum tertutup
        if !WinWaitClose("Confirm Message", , 2) {
            if WinActive("Confirm Message")
                Send("{Space}")
        }
    } else {
        BatalManual("Audit Timeout", "Dialog 'Confirm Message' tidak muncul (> 10 detik).`nSilakan lanjutkan Audit secara MANUAL.")
        return false
    }

    ; Tunggu hasil audit dari SemarMsgBox maksimal 10 detik
    if WinWaitActive(SemarMsgBox, , 10) {
        auditSuksesPopup := false
        Loop 30 {
            if GetKeyState("Esc", "P")
                return false
            try {
                msgTxt := ControlGetText("Static1", SemarMsgBox)
                if (msgTxt = "Audit Bill Success!") {
                    auditSuksesPopup := true
                    Sleep 50
                    if WinActive(SemarMsgBox)
                        SendInput("{NumpadEnter}")
                    WinWaitClose(SemarMsgBox, , 3)
                    break
                } else if (msgTxt != "") {
                    ; Pesan lain muncul (misal stok kurang / gagal audit), jangan klik sembarang
                    return false
                }
            }
            Sleep 100
        }
        if !auditSuksesPopup
            return false
    } else {
        BatalManual("Audit Timeout", "Popup hasil Audit tidak muncul (> 10 detik).`nSilakan cek status dan lanjutkan MANUAL.")
        return false
    }

    try {
        Sleep 300
        if (ControlGetText(statusSituation, semarProcess) = "Audit") {
            if autoNew {
                ControlClick(buttonNew, classSemarClient)
                tungguALkosong()
                Sleep 50
                ControlFocus(fieldScanningCode, classSemarClient)
                if jalankanTambahan {
                    Sleep 100
                    fungsiTambahan()
                }
            }
            return true
        } else {
            MsgBox("Belum di AUDIT`nCek stock atau ulangi jika jaringan buruk", "Info", "Icon!")
            return false
        }
    } catch {
        return false
    }
}

NumpadDel:: {
    global isBusy, classSemarClient
    if isBusy
        return

    isBusy := true
    try {
        newAudit()
        Sleep 50
        if WinActive(classSemarClient)
            MouseClick("left", 48, 142)
    } finally {
        isBusy := false
    }
}

newAudit() {
    global classSemarClient, buttonNew, fieldScanningCode
    if (classSemarClient = "" || !WinExist(classSemarClient))
        return

    try {
        ControlClick(buttonNew, classSemarClient)
        Sleep 100
        tungguALkosong()
        ControlFocus(fieldScanningCode, classSemarClient)
    }
}

; ==============================================================================
; SCANNING, PRINT 2X (ANTI-MACET <= 10 DETIK), AUDIT, NEW & FUNGSI TAMBAHAN
; ==============================================================================
End:: {
    global tercetak, teks, teks2, jumlahAL, hasilAkhir, hasilAkhir2, bijian, readyforprint, JUMLAHPRINT 
    global classSemarClient, buttonSave, SemarMsgBox, fieldNumberAL, buttonPrint
    global isBusy, SAVE_TIMEOUT_MS, AL_TIMEOUT_MS, PRINT_TIMEOUT_MS, WIN_TIMEOUT_SEC

    if isBusy
        return
    if (classSemarClient = "" || !WinExist(classSemarClient))
        return

    if (!KontrolAda(buttonSave, classSemarClient) || !KontrolAda(buttonPrint, classSemarClient)) {
        BatalManual("Kontrol Tidak Ditemukan", "Tombol Save atau Print tidak terdeteksi di SemarClient.`nOtomatisasi dibatalkan, silakan lanjutkan MANUAL.")
        return
    }

    isBusy := true
    try {
        readyforprint := 0
        tercetak := 0

        ; --- TAHAP 1: KLIK SAVE & TUNGGU POP-UP (MAKSIMAL 30 DETIK) ---
        saveStart := A_TickCount
        try {
            ControlClick(buttonSave, classSemarClient)
        } catch {
            BatalManual("Gagal Klik Save", "Tidak dapat menekan tombol Save.`nSilakan lanjutkan MANUAL.")
            return
        }

        Loop {
            if GetKeyState("Esc", "P") {
                CustomTrayTip("DIBATALKAN", "Proses dihentikan oleh pengguna (Esc).", 3000)
                return
            }
            if (A_TickCount - saveStart > SAVE_TIMEOUT_MS) {
                BatalManual("Timeout Save", "Menunggu popup Save melebihi 30 detik.`nOtomatisasi dibatalkan, silakan lanjutkan MANUAL.")
                return
            }

            if WinActive(SemarMsgBox) {
                try {
                    pesanSave := ControlGetText("Static1", SemarMsgBox)
                    if (pesanSave = "Save Bill Success!") {
                        readyforprint := 1
                        Sleep 100
                        if WinActive(SemarMsgBox)
                            SendInput("{NumpadEnter}")
                        WinWaitClose(SemarMsgBox, , 3)
                        break
                    } else if (pesanSave != "") {
                        ; Popup selain sukses (misal error validasi / peringatan) -> STOP untuk manual
                        CustomTrayTip("SAVE PERLU PERHATIAN", "Muncul pesan: " pesanSave "`nOtomatisasi dibatalkan agar dilanjutkan manual.", 5000)
                        return
                    }
                }
            }
            Sleep(100)
        }

        if (readyforprint != 1)
            return

        ; --- TAHAP 2: AMBIL NOMOR AL & HITUNG BARIS DATA (MAKSIMAL 10 DETIK) ---
        alStart := A_TickCount
        nomorALBaru := ""
        Loop {
            if GetKeyState("Esc", "P") {
                CustomTrayTip("DIBATALKAN", "Proses dihentikan oleh pengguna (Esc).", 3000)
                return
            }
            if (A_TickCount - alStart > AL_TIMEOUT_MS) {
                BatalManual("Timeout Nomor AL", "Nomor AL tidak kunjung terbaca (> 10 detik).`nOtomatisasi dibatalkan, silakan lanjutkan MANUAL.")
                return
            }
            try {
                kandidatAL := Trim(ControlGetText(fieldNumberAL, classSemarClient))
                if (kandidatAL != "" && kandidatAL != "0000000000") {
                    nomorALBaru := kandidatAL
                    break
                }
            }
            Sleep(100)
        }

        ; Hitung baris tabel secara aman dan cegah double-counting untuk nomor AL yang sama
        barisTerbaca := hitungBarisData()
        if (nomorALBaru != teks) {
            teks2       := teks
            hasilAkhir2 := hasilAkhir
            teks        := nomorALBaru
            hasilAkhir  += bijian + barisTerbaca
            jumlahAL++
            SimpanHasilPersisten()
            UpdateHUD()
        }

        ; --- TAHAP 3: PRINT 2 KALI (KLIK 1X PER CETAKAN, TIMEOUT KETAT <= 10 DETIK) ---
        cetakBerhasil := 0
        Loop JUMLAHPRINT {
            cetakKe := A_Index

            ; 3A. Tunggu tombol Print siap/enabled maksimal 10 detik
            waitBtnStart := A_TickCount
            btnSiap := false
            Loop {
                if GetKeyState("Esc", "P") {
                    CustomTrayTip("DIBATALKAN", "Print ke-" cetakKe " dibatalkan (Esc). Silakan lanjutkan manual.", 4000)
                    return
                }
                if (A_TickCount - waitBtnStart > PRINT_TIMEOUT_MS) {
                    BatalManual(
                        "Print Dibatalkan (> 10 Detik)",
                        "Tombol Print tidak siap dalam 10 detik pada cetakan ke-" cetakKe ".`n"
                        . "Seluruh otomatisasi dibatalkan agar dilanjutkan secara MANUAL."
                    )
                    return
                }
                try {
                    if (WinExist(classSemarClient) && ControlGetEnabled(buttonPrint, classSemarClient)) {
                        btnSiap := true
                        break
                    }
                }
                Sleep(100)
            }

            if !btnSiap
                return

            ; 3B. Klik tombol Print TEPAT SATU KALI (tidak pernah diklik berulang dalam loop)
            try {
                ControlFocus(buttonPrint, classSemarClient)
                Sleep(50)
                ControlClick(buttonPrint, classSemarClient)
            } catch {
                BatalManual(
                    "Gagal Klik Print",
                    "Gagal menekan tombol Print pada cetakan ke-" cetakKe ".`n"
                    . "Seluruh otomatisasi dibatalkan agar dilanjutkan secara MANUAL."
                )
                return
            }

            ; 3C. Tunggu jendela ProgressForm muncul maksimal 10 detik (tanpa kirim Enter ngawur)
            waitFormStart := A_TickCount
            formTerdeteksi := false
            Loop {
                if GetKeyState("Esc", "P") {
                    CustomTrayTip("DIBATALKAN", "Menunggu ProgressForm dibatalkan (Esc). Silakan lanjutkan manual.", 4000)
                    return
                }
                if WinExist("ProgressForm") {
                    formTerdeteksi := true
                    break
                }
                if (A_TickCount - waitFormStart > PRINT_TIMEOUT_MS) {
                    BatalManual(
                        "Timeout Print (> 10 Detik)",
                        "Jendela Print (ProgressForm) tidak muncul dalam 10 detik pada cetakan ke-" cetakKe ".`n"
                        . "Seluruh otomatisasi DIBATALKAN demi keamanan data. Silakan lanjutkan secara MANUAL."
                    )
                    return
                }
                Sleep(50)
            }

            if !formTerdeteksi
                return

            ; 3D. Tunggu ProgressForm selesai/hilang maksimal 10 detik
            waitCloseStart := A_TickCount
            Loop {
                if GetKeyState("Esc", "P") {
                    CustomTrayTip("DIBATALKAN", "Menunggu selesai cetak dibatalkan (Esc). Silakan lanjutkan manual.", 4000)
                    return
                }
                if !WinExist("ProgressForm") {
                    cetakBerhasil++
                    break
                }
                if (A_TickCount - waitCloseStart > PRINT_TIMEOUT_MS) {
                    BatalManual(
                        "Timeout Render Print (> 10 Detik)",
                        "ProgressForm tidak kunjung selesai (> 10 detik) pada cetakan ke-" cetakKe ".`n"
                        . "Seluruh otomatisasi DIBATALKAN demi keamanan data. Silakan lanjutkan secara MANUAL."
                    )
                    return
                }
                Sleep(50)
            }

            Sleep(300)
        }

        ; Pastikan kedua cetakan benar-benar tuntas sebelum lanjut Audit
        if (cetakBerhasil != JUMLAHPRINT)
            return

        tercetak := 1
        readyforprint := 0
        SimpanHasilPersisten()
        UpdateHUD()

        if (hasilAkhir > 3400) {
            CustomTrayTip("SAATNYA ISTIRAHAT KE-DUA", " Kurangi kecepatan! `n Liyane ora kebagian garapan! `n`n " hasilAkhir, 5000)
        }

        ; --- TAHAP 4: LANGSUNG AUDIT, TUNGGU SUKSES, CLEAR ALL (NEW), LALU fungsiTambahan() ---
        if (tercetak = 1) {
            bijian := 0
            if WinExist(classSemarClient) {
                WinActivate(classSemarClient)
                if !WinWaitActive(classSemarClient, , WIN_TIMEOUT_SEC) {
                    BatalManual("Timeout SemarClient", "Window SemarClient tidak aktif dalam " WIN_TIMEOUT_SEC " detik sebelum Audit.`nSilakan lanjutkan Audit secara MANUAL.")
                    return
                }
                Sleep(250)

                ; autoNew := false karena kliknew() yang akan membersihkan form & fokus ke fieldToBranch
                if Auditing(false, false) {
                    if kliknew() {
                        Sleep(150)
                        fungsiTambahan()
                    }
                }
            }
        }

        UpdateHUD()
        ToolTip(" " hasilAkhir "/" jumlahAL " | " teks "<<`n " hasilAkhir2 "/" (jumlahAL > 0 ? jumlahAL - 1 : 0) " | " teks2, 0, 0)
        SetTimer(() => ToolTip(), -3500)
    } finally {
        readyforprint := 0
        isBusy := false
    }
}

^!V:: {
    global teks
    if (teks != "")
        SendText(teks)
}

Home:: {
    global tercetak, classSemarClient, buttonNew, fieldToBranch, isBusy
    if isBusy
        return
    if (classSemarClient = "" || !WinExist(classSemarClient))
        return

    isBusy := true
    try {
        ControlClick(buttonNew, classSemarClient)
        Sleep(100)
        tungguALkosong()
        ControlFocus(fieldToBranch, classSemarClient)
        tercetak := 0
    } catch {
        ; Abaikan jika kontrol sedang tidak tersedia
    } finally {
        isBusy := false
    }
}

tungguALkosong() {
    global fieldNumberAL, classSemarClient, buttonNew, SemarMsgBox

    if (classSemarClient = "" || !WinExist(classSemarClient))
        return false

    Loop 20 {
        if GetKeyState("Esc", "P")
            return false
        if WinActive(SemarMsgBox)
            return false ; Ada dialog peringatan/konfirmasi, berhenti agar tidak klik New ngawur

        try {
            alTxt := Trim(ControlGetText(fieldNumberAL, classSemarClient))
            if (alTxt = "0000000000" || alTxt = "") {
                return true
            }
            ; Ulangi klik New hanya setiap 5 iterasi (~1 detik) agar tidak spam klik
            if (Mod(A_Index, 5) = 0) {
                ControlClick(buttonNew, classSemarClient)
            }
        } catch {
            return false
        }
        Sleep 200
    }
    return false
}

kliknew() {
    global tercetak, classSemarClient, statusSituation, semarProcess
    global buttonNew, fieldToBranch, WIN_TIMEOUT_SEC

    if (classSemarClient = "" || !WinExist(classSemarClient))
        return false

    if !WinWaitActive(classSemarClient, , WIN_TIMEOUT_SEC)
        return false

    Loop 20 {
        if GetKeyState("Esc", "P")
            return false
        try {
            if (StrLen(Trim(ControlGetText(statusSituation, semarProcess))) > 2)
                break
        }
        Sleep 100
    }

    try {
        Sleep(400)
        ControlClick(buttonNew, classSemarClient)
        Sleep(100)
        if !tungguALkosong()
            return false
        ControlFocus(fieldToBranch, classSemarClient)
        tercetak := 0
        return true
    } catch {
        return false
    }
}

; ==============================================================================
; GLOBAL EMERGENCY KILL, SUSPEND, HELP, RELOAD & RESET COUNTER
; ==============================================================================
#SuspendExempt
; Ctrl + Q : Emergency Kill di segala situasi (saat macet / loop / tunggu jendela)
*^q:: {
    try DllCall("kernel32\ExitProcess", "UInt", 0)
    ExitApp()
}

; Alt + S : Suspend & Unsuspend
!s:: {
    Suspend(-1)
    status := A_IsSuspended ? "TERJEDA" : "AKTIF"
    UpdateHUD()
    ToolTip("PERCEPATAN SAAT INI " status, 100, 100)
    SetTimer(() => ToolTip(), -1500)
}

; F5 : Khusus Reload()
F5:: Reload()

; Alt + R : Reset counter ke 0
!r:: {
    ResetHasilHarian(FormatTime(, "yyyyMMdd"))
    ToolTip("COUNTER DI-RESET KE 0", 100, 100)
    SetTimer(() => ToolTip(), -1500)
}

; Alt + H : Help Shortcut
!h:: {
    helpText := "
    (
    === DAFTAR SHORTCUT SEMAR AUTOMATION ===
    [F1]        : Semarang The -> Perhiasan
    [F2]        : Semarang The -> Pesanan
    [F3]        : Isi Memo & Ke Borang Scanning Code
    [End]       : Save -> Print 2x (Max 10s) -> Audit -> New -> Memo
    [Home]      : New / Bersihkan Form
    [NumpadIns] : Audit Manual
    [NumpadDel] : New Audit Manual
    [Ctrl+Alt+V]: Paste Nomor AL Terakhir
    [Esc]       : Batalkan Otomatisasi Yang Sedang Berjalan
    [Alt+S]     : Suspend / Unsuspend Script
    [Alt+R]     : Reset Counter PCS & AL ke 0
    [Alt+H]     : Tampilkan Bantuan Ini
    [F5]        : Reload Script
    [Ctrl+Q]    : FORCE EXIT / KILL Script (Darurat Macet)


    Automation by IG: @bayurohmand ♥
    )"
    MsgBox(helpText, "Jendela Bantuan", "Iconi")
}

$NumpadSub:: {
    if WinActive("Sortir Pintar")
        SendInput "+{Tab}"
    else
        Send "{NumpadSub}"
}

$NumpadAdd:: {
    if WinActive("Sortir Pintar")
        SendInput "{Tab}"
    else
        Send "{NumpadAdd}"
}
#SuspendExempt False

; ==============================================================================
; HITUNG BARIS DATA TABEL SECARA AMAN & TERVALIDASI
; ==============================================================================
hitungBarisData() {
    global classSemarClient, WIN_TIMEOUT_SEC

    if (classSemarClient = "" || !WinExist(classSemarClient))
        return 0

    savedClip := ClipboardAll()
    prevCoordMode := A_CoordModeMouse
    try {
        WinActivate(classSemarClient)
        if !WinWaitActive(classSemarClient, , WIN_TIMEOUT_SEC)
            return 0

        ; Klik relatif terhadap tengah jendela SemarClient (bukan tengah layar global)
        WinGetPos(&wx, &wy, &ww, &wh, classSemarClient)
        if (ww <= 0 || wh <= 0)
            return 0

        CoordMode("Mouse", "Window")
        Sleep 30
        Click(ww // 2, wh // 2)
        Sleep 50

        ; Pastikan klik tidak jatuh ke input teks (EDIT / RICHEDIT)
        try {
            fokusCtrl := ControlGetClassNN(ControlGetFocus("A"))
            if RegExMatch(fokusCtrl, "i)(EDIT|RICHEDIT)") {
                return 0
            }
        }

        A_Clipboard := ""
        Sleep 30
        Send("^a")
        Sleep 100
        Send("^c")

        if !ClipWait(2) {
            return 0
        }

        rawData := A_Clipboard

        ; Validasi format tabel: DataGridView harus memiliki pemisah kolom Tab (`t)
        if !InStr(rawData, "`t") {
            return 0
        }

        validRows := 0
        rows := StrSplit(Trim(rawData, "`r`n"), "`n")
        for rowText in rows {
            cleaned := Trim(rowText, "`r")
            if (Trim(cleaned, " `t") = "")
                continue
            ; Hanya hitung baris yang benar-benar memiliki struktur kolom tabel
            if InStr(cleaned, "`t")
                validRows++
        }

        ; Baris pertama yang valid adalah header tabel, sisanya adalah baris data
        return (validRows > 1) ? (validRows - 1) : 0
    } catch {
        return 0
    } finally {
        CoordMode("Mouse", prevCoordMode)
        A_Clipboard := savedClip
        savedClip := ""
    }
}
