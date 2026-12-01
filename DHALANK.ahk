#Requires AutoHotkey v2.0
#SingleInstance Force
SetTitleMatchMode 2 ; Mengaktifkan pencarian judul jendela yang lebih fleksibel

; ==============================================================================
; GLOBAL VARIABLES & PERSISTENCE CONFIG
; ==============================================================================
global LocalDir       := "C:\AHKv2"
global HasilINI       := LocalDir "\hasil.ini"
global tanggalAktif   := FormatTime(, "yyyyMMdd")

global RankDir        := "Z:\AHKv2"
global RankINI        := RankDir "\scanner.ini"
global RankLock       := RankDir "\scanner.lock"
global myPCKey        := A_ComputerName
global zConnected     := false
global myRankStr      := ""
global totalPeserta   := 0
global SYNC_INTERVAL  := 900000 ; 15 menit (15 * 60 * 1000 ms)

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

; Variabel Kontrol (Akan diisi oleh SetupProfile)
global semarProcess := "", classSemarClient := "", SemarMsgBox := "", fieldScanningCode := ""
global fieldToBranch := "", buttonSave := "", buttonPrint := "", buttonAudit := ""
global statusSituation := "", buttonNew := "", fieldNumberAL := "", fieldWarehouse := ""
global fieldDate := "", fieldEmployee := "", fieldMemo := "", fieldSearch := "", workerIdentity := ""

; Referensi UI Mini Overlay (Tema Light)
global hudGui := 0
global hudTerlihat := false
global hudW := 216, hudH := 85
global lblTotal := 0, lblAL := 0, lblLastAL := 0, lblStatus := 0, lblRank := 0

MuatHasilPersisten()
BangunMiniHUD()
SinkronPeringkat()
SetTimer(PantauHUD, 250)
SetTimer(SinkronPeringkat, SYNC_INTERVAL)

; ==============================================================================
; PERSISTENCE & DAILY RESET (C:\AHKv2\hasil.ini)
; ==============================================================================
MuatHasilPersisten() {
    global LocalDir, HasilINI, tanggalAktif
    global hasilAkhir, hasilAkhir2, jumlahAL, teks, teks2

    if !DirExist(LocalDir)
        DirCreate(LocalDir)

    tglSekarang := FormatTime(, "yyyyMMdd")
    tglTersimpan := IniRead(HasilINI, "Meta", "Tanggal", "")

    if (tglTersimpan != "" && tglTersimpan != tglSekarang) {
        ResetHasilHarian(tglSekarang, false)
        return
    }

    tanggalAktif := tglSekarang
    if (tglTersimpan = "")
        IniWrite(tanggalAktif, HasilINI, "Meta", "Tanggal")

    hasilAkhir  := Integer(IniRead(HasilINI, "Statistik", "HasilAkhir", 0))
    hasilAkhir2 := Integer(IniRead(HasilINI, "Statistik", "HasilAkhir2", 0))
    jumlahAL    := Integer(IniRead(HasilINI, "Statistik", "JumlahAL", 0))
    teks        := IniRead(HasilINI, "Statistik", "Teks", "")
    teks2       := IniRead(HasilINI, "Statistik", "Teks2", "")
}

SimpanHasilPersisten() {
    global LocalDir, HasilINI, tanggalAktif
    global hasilAkhir, hasilAkhir2, jumlahAL, teks, teks2

    tglSekarang := FormatTime(, "yyyyMMdd")
    if (tanggalAktif != tglSekarang) {
        ResetHasilHarian(tglSekarang, true)
        return
    }

    if !DirExist(LocalDir)
        DirCreate(LocalDir)

    IniWrite(tanggalAktif, HasilINI, "Meta", "Tanggal")
    IniWrite(hasilAkhir,   HasilINI, "Statistik", "HasilAkhir")
    IniWrite(hasilAkhir2,  HasilINI, "Statistik", "HasilAkhir2")
    IniWrite(jumlahAL,     HasilINI, "Statistik", "JumlahAL")
    IniWrite(teks,         HasilINI, "Statistik", "Teks")
    IniWrite(teks2,        HasilINI, "Statistik", "Teks2")
}

ResetHasilHarian(tglBaru, syncRank := true) {
    global HasilINI, tanggalAktif
    global hasilAkhir, hasilAkhir2, jumlahAL, teks, teks2, bijian

    tanggalAktif := tglBaru
    hasilAkhir   := 0
    hasilAkhir2  := 0
    jumlahAL     := 0
    bijian       := 0
    teks         := ""
    teks2        := ""

    IniWrite(tanggalAktif, HasilINI, "Meta", "Tanggal")
    IniWrite(0,            HasilINI, "Statistik", "HasilAkhir")
    IniWrite(0,            HasilINI, "Statistik", "HasilAkhir2")
    IniWrite(0,            HasilINI, "Statistik", "JumlahAL")
    IniWrite("",           HasilINI, "Statistik", "Teks")
    IniWrite("",           HasilINI, "Statistik", "Teks2")

    UpdateHUD()
    if syncRank
        SinkronPeringkat()
}

; ==============================================================================
; RANKING MULTI-PC (Z:\AHKv2\scanner.ini) - TIAP 15 MENIT, TANPA RANK JIKA OFF
; ==============================================================================
CekKoneksiZ() {
    global RankDir
    try {
        if !DirExist("Z:\")
            return false
        if !DirExist(RankDir) {
            DirCreate(RankDir)
        }
        return DirExist(RankDir)
    } catch {
        return false
    }
}

SinkronPeringkat() {
    global RankDir, RankINI, RankLock, myPCKey
    global hasilAkhir, jumlahAL, teks, zConnected, myRankStr, totalPeserta

    tglSekarang := FormatTime(, "yyyyMMdd")

    if !CekKoneksiZ() {
        zConnected := false
        myRankStr := ""
        totalPeserta := 0
        UpdateHUD()
        return
    }

    locked := false
    Loop 30 {
        if !FileExist(RankLock) {
            try {
                FileAppend(myPCKey " | " A_Now, RankLock)
                locked := true
                break
            }
        }
        if FileExist(RankLock) {
            try {
                if (DateDiff(A_Now, FileGetTime(RankLock, "M"), "Seconds") > 15)
                    FileDelete(RankLock)
            }
        }
        Sleep(100)
    }

    try {
        tglFile := IniRead(RankINI, "Meta", "Tanggal", "")
        if (tglFile != "" && tglFile != tglSekarang) {
            try FileDelete(RankINI)
        }
        IniWrite(tglSekarang, RankINI, "Meta", "Tanggal")

        IniWrite(hasilAkhir, RankINI, myPCKey, "PCS")
        IniWrite(jumlahAL,   RankINI, myPCKey, "AL")
        IniWrite(teks,       RankINI, myPCKey, "LastAL")
        IniWrite(A_Now,      RankINI, myPCKey, "Updated")

        secRaw := IniRead(RankINI)
        peserta := []

        for line in StrSplit(Trim(secRaw, "`r`n"), "`n") {
            pc := Trim(line, "`r")
            if (pc = "" || pc = "Meta")
                continue

            upd := IniRead(RankINI, pc, "Updated", "")
            if (SubStr(upd, 1, 8) != tglSekarang)
                continue

            pcsVal := Integer(IniRead(RankINI, pc, "PCS", 0))
            alVal  := Integer(IniRead(RankINI, pc, "AL", 0))
            peserta.Push({pc: pc, pcs: pcsVal, al: alVal})
        }

        n := peserta.Length
        Loop n {
            i := A_Index
            Loop n - i {
                j := A_Index
                a := peserta[j]
                b := peserta[j + 1]
                tukar := (b.pcs > a.pcs) || (b.pcs = a.pcs && b.al > a.al)
                if tukar {
                    peserta[j] := b
                    peserta[j + 1] := a
                }
            }
        }

        zConnected := true
        totalPeserta := peserta.Length
        myRankStr := ""

        for idx, item in peserta {
            if (item.pc = myPCKey) {
                myRankStr := "#" idx
                break
            }
        }

        UpdateHUD()
    } catch {
        zConnected := false
        myRankStr := ""
        totalPeserta := 0
        UpdateHUD()
    } finally {
        if locked && FileExist(RankLock) {
            try FileDelete(RankLock)
        }
    }
}

; ==============================================================================
; MINI UI OVERLAY TEMA LIGHT (Y=63, KANAN MEPET DEVICE WIDTH - 3)
; ==============================================================================
BangunMiniHUD() {
    global hudGui, hudW, hudH, lblTotal, lblAL, lblLastAL, lblStatus, lblRank

    hudGui := Gui("-Caption +ToolWindow +AlwaysOnTop +Border", "SemarHUD")
    hudGui.BackColor := "F8FAFC"
    hudGui.MarginX := 8
    hudGui.MarginY := 6

    hdr := hudGui.Add("Text", "x8 y6 w96 h16 c0F172A BackgroundTrans", "SCANNER")
    hdr.SetFont("s8 Bold", "Segoe UI")
    hdr.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    lblRank := hudGui.Add("Text", "x104 y6 w62 h16 Center c0369A1 BackgroundTrans", "")
    lblRank.SetFont("s8 Bold", "Segoe UI")
    lblRank.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    lblStatus := hudGui.Add("Text", "x166 y6 w42 h16 Right c15803D BackgroundTrans", "AKTIF")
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

    foot := hudGui.Add("Text", "x8 y65 w200 h14 Right c64748B BackgroundTrans", "by @bayurohmand")
    foot.SetFont("s7 Italic", "Segoe UI")
    foot.OnEvent("Click", (*) => PostMessage(0xA1, 2, , , hudGui))

    UpdateHUD()
}

UpdateHUD() {
    global hudGui, lblTotal, lblAL, lblLastAL, lblStatus, lblRank
    global hasilAkhir, jumlahAL, teks, zConnected, myRankStr, totalPeserta

    if !IsObject(hudGui)
        return

    lblTotal.Value  := "PCS: " hasilAkhir
    lblAL.Value     := "AL: " jumlahAL
    lblLastAL.Value := "Last: " (teks != "" ? teks : "-")

    if (zConnected && myRankStr != "") {
        lblRank.Value := (totalPeserta > 0) ? (myRankStr "/" totalPeserta) : myRankStr
    } else {
        lblRank.Value := ""
    }

    if A_IsSuspended {
        lblStatus.Value := "JEDA"
        lblStatus.SetFont("cDC2626")
    } else {
        lblStatus.Value := "AKTIF"
        lblStatus.SetFont("c15803D")
    }
}

PantauHUD() {
    global hudGui, hudTerlihat, hudW, hudH, tanggalAktif, classSemarClient

    tglSekarang := FormatTime(, "yyyyMMdd")
    if (tanggalAktif != tglSekarang) {
        ResetHasilHarian(tglSekarang, true)
    }

    if !IsObject(hudGui)
        return

    aktifSemar := (classSemarClient != "" && WinActive(classSemarClient)) || WinActive("ahk_exe SemarClient.exe")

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

; ==============================================================================
; PERINGATAN (TEMA LIGHT)
; ==============================================================================
CustomTrayTip(title, message, duration := 3000) {
    trayGui := Gui("-Caption +AlwaysOnTop +ToolWindow +Border")
    trayGui.BackColor := "FEF9C3"
    trayGui.SetFont("s11 Bold", "Segoe UI")
    trayGui.Add("Text", "w250 c0F172A BackgroundTrans", title)
    trayGui.SetFont("s10", "Segoe UI")
    trayGui.Add("Text", "w250 c334155 BackgroundTrans", message)

    MonitorGetWorkArea(1, &Left, &Top, &Right, &Bottom)

    trayGui.Show("Hide")
    trayGui.GetPos(,, &Width, &Height)

    PosX := Right - Width - 15
    PosY := Bottom - Height - 105

    trayGui.Show("NA x" PosX " y" PosY)

    SetTimer(() => trayGui.Destroy(), -duration)
}

; ==============================================================================
; GUI SELECTION & AUTO-DETECTION (TEMA LIGHT)
; ==============================================================================
GuiA := Gui("+AlwaysOnTop", "Automation for Scanning Operator | @bayurohmand")
GuiA.BackColor := "F8FAFC"
GuiA.SetFont("s11 Bold", "Segoe UI")
GuiA.Add("Text", "Center w250 c0F172A BackgroundTrans", "PILIH VERSI SEMAR CLIENT RUNTIME ENV")
GuiA.SetFont("s11", "Segoe UI")
Dropdown := GuiA.Add("DropDownList", "w200 Choose2", ["r7", "r8", "r11", "r12"])

if WinExist("ahk_class WindowsForms10.Window.8.app.0.141b42a_r11_ad1") {
    Dropdown.Choose(3)
}
else if WinExist("ahk_class WindowsForms10.Window.8.app.0.13965fa_r8_ad1") {
    Dropdown.Choose(2)
}
else if WinExist("ahk_class WindowsForms10.Window.8.app.0.13965fa_r7_ad1") {
    Dropdown.Choose(1)
}
else if WinExist("ahk_class WindowsForms10.Window.8.app.0.13965fa_r12_ad1") {
    Dropdown.Choose(4)
}

BtnLanjut := GuiA.Add("Button", "w200 Default", "Lanjut")
BtnLanjut.OnEvent("Click", PilihAplikasi)
GuiA.Show()

PilihAplikasi(*) {
    global profile := Dropdown.Text

    SetupProfile()
    GuiA.Destroy()
    PantauHUD()
}

SetupProfile() {
    global

    semarProcess   := "ahk_exe SemarClient.exe"
    SemarMsgBox    := "ahk_class #32770"

    if (profile = "r8") {
        classSemarClient  := "ahk_class WindowsForms10.Window.8.app.0.13965fa_r8_ad1"
        statusSituation   := "WindowsForms10.STATIC.app.0.13965fa_r8_ad13"
        fieldNumberAL     := "WindowsForms10.Window.b.app.0.13965fa_r8_ad15"
        fieldToBranch     := "WindowsForms10.EDIT.app.0.13965fa_r8_ad12"
        fieldWarehouse    := "WindowsForms10.EDIT.app.0.13965fa_r8_ad14"
        fieldScanningCode := "WindowsForms10.EDIT.app.0.13965fa_r8_ad15"
        fieldMemo         := "WindowsForms10.RICHEDIT50W.app.0.13965fa_r8_ad11"
        buttonNew         := "WindowsForms10.BUTTON.app.0.13965fa_r8_ad110"
        buttonSave        := "WindowsForms10.BUTTON.app.0.13965fa_r8_ad19"
        buttonAudit       := "WindowsForms10.BUTTON.app.0.13965fa_r8_ad17"
        buttonPrint       := "WindowsForms10.BUTTON.app.0.13965fa_r8_ad18"
    }
    else if (profile = "r7") {
        classSemarClient  := "ahk_class WindowsForms10.Window.8.app.0.13965fa_r7_ad1"
        statusSituation   := "WindowsForms10.STATIC.app.0.13965fa_r7_ad13"
        fieldNumberAL     := "WindowsForms10.Window.b.app.0.13965fa_r7_ad15"
        fieldToBranch     := "WindowsForms10.EDIT.app.0.13965fa_r7_ad12"
        fieldWarehouse    := "WindowsForms10.EDIT.app.0.13965fa_r7_ad14"
        fieldMemo         := "WindowsForms10.RICHEDIT50W.app.0.13965fa_r7_ad11"
        fieldScanningCode := "WindowsForms10.EDIT.app.0.13965fa_r7_ad15"
        buttonNew         := "WindowsForms10.BUTTON.app.0.13965fa_r7_ad110"
        buttonSave        := "WindowsForms10.BUTTON.app.0.13965fa_r7_ad19"
        buttonAudit       := "WindowsForms10.BUTTON.app.0.13965fa_r7_ad17"
        buttonPrint       := "WindowsForms10.BUTTON.app.0.13965fa_r7_ad18"
    }
    else if (profile = "r11") {
        classSemarClient  := "ahk_class WindowsForms10.Window.8.app.0.141b42a_r11_ad1"
        statusSituation   := "WindowsForms10.STATIC.app.0.141b42a_r11_ad13"
        fieldNumberAL     := "WindowsForms10.Window.b.app.0.141b42a_r11_ad15"
        fieldToBranch     := "WindowsForms10.EDIT.app.0.141b42a_r11_ad12"
        fieldWarehouse    := "WindowsForms10.EDIT.app.0.141b42a_r11_ad14"
        fieldMemo         := "WindowsForms10.RICHEDIT50W.app.0.141b42a_r11_ad11"
        fieldScanningCode := "WindowsForms10.EDIT.app.0.141b42a_r11_ad15"
        buttonNew         := "WindowsForms10.BUTTON.app.0.141b42a_r11_ad110"
        buttonSave        := "WindowsForms10.BUTTON.app.0.141b42a_r11_ad19"
        buttonAudit       := "WindowsForms10.BUTTON.app.0.141b42a_r11_ad17"
        buttonPrint       := "WindowsForms10.BUTTON.app.0.141b42a_r11_ad18"
    }
    else if (profile = "r12") {
        classSemarClient  := "ahk_class WindowsForms10.Window.8.app.0.13965fa_r12_ad1"
        statusSituation   := "WindowsForms10.STATIC.app.0.13965fa_r12_ad13"
        fieldNumberAL     := "WindowsForms10.Window.b.app.0.13965fa_r12_ad19"
        fieldToBranch     := "WindowsForms10.EDIT.app.0.13965fa_r12_ad13"
        fieldWarehouse    := "WindowsForms10.EDIT.app.0.13965fa_r12_ad15"
        fieldDate         := "WindowsForms10.EDIT.app.0.13965fa_r12_ad12"
        fieldEmployee     := "WindowsForms10.EDIT.app.0.13965fa_r12_ad14"
        fieldMemo         := "WindowsForms10.RICHEDIT50W.app.0.13965fa_r12_ad11"
        fieldScanningCode := "WindowsForms10.EDIT.app.0.13965fa_r12_ad16"
        fieldSearch       := "WindowsForms10.EDIT.app.0.13965fa_r12_ad11"
        buttonNew         := "WindowsForms10.BUTTON.app.0.13965fa_r12_ad110"
        buttonSave        := "WindowsForms10.BUTTON.app.0.13965fa_r12_ad19"
        buttonAudit       := "WindowsForms10.BUTTON.app.0.13965fa_r12_ad17"
        buttonPrint       := "WindowsForms10.BUTTON.app.0.13965fa_r12_ad18"
    }
    else {
        MsgBox("SORRY, Variables are not configured, the program cannot run to this PC.")
    }
}

; ==============================================================================
; HOTKEYS CABANG & WAREHOUSE (F1 & F2) + FUNGSI TAMBAHAN (F3)
; ==============================================================================
$F1:: hewer("Semarang The", "Perhiasan", "{F1}")
$F2:: hewer("Semarang The", "Pesanan", "{F2}")
$F3:: fungsiTambahan()

hewer(cabang, werhos, salah) {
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
    Auditing()
    Sleep 50
    MouseClick("left", 48, 142)
}

Auditing(jalankanTambahan := false) {
    if !WinExist(classSemarClient)
        return false

    ControlClick(buttonAudit, classSemarClient)

    if WinWaitActive("Confirm Message", , 30) {
        Sleep 100
        ControlClick("Button1", "Confirm Message")
        Send("{Space}")
    }

    if WinWaitActive(SemarMsgBox, , 30) {
        Loop 20 {
            try {
                if (ControlGetText("Static1", semarProcess) = "Audit Bill Success!") {
                    Sleep 50
                    SendInput("{NumpadEnter}")
                    break
                }
            }
            Sleep 100
        }
    }

    try {
        Sleep 300
        if (ControlGetText(statusSituation, semarProcess) = "Audit") {
            ControlClick(buttonNew, classSemarClient)
            tungguALkosong()
            Sleep 50
            ControlFocus(fieldScanningCode, classSemarClient)
            if jalankanTambahan {
                Sleep 100
                fungsiTambahan()
            }
            return true
        } else {
            MsgBox("Belum di AUDIT`nCek stock atau ulangi jika jaringan buruk", "Info", "Icon!")
            return false
        }
    }
    return false
}

NumpadDel:: {
    newAudit()
    Sleep 50
    MouseClick("left", 48, 142)
}

newAudit() {
    try {
        ControlClick(buttonNew, classSemarClient)
        Sleep 100
        tungguALkosong()
        ControlFocus(fieldScanningCode, classSemarClient)
    }
}

; ==============================================================================
; SCANNING, PRINT 2X, AUDIT, NEW & FUNGSI TAMBAHAN
; ==============================================================================
End:: {
    global tercetak, teks, teks2, jumlahAL, hasilAkhir, hasilAkhir2, bijian, readyforprint
    if !WinExist(classSemarClient)
        return

    StartTime := A_TickCount
    MaxTimeout := 500000

    ; --- TAHAP 1: KLIK SAVE & TUNGGU POP-UP ---
    ControlClick(buttonSave, classSemarClient)
    Loop {
        if GetKeyState("Esc", "P") {
            return
        }
        if (A_TickCount - StartTime > MaxTimeout) {
            MsgBox("Timeout 5 Menit: Gagal Save.", "Error", "Iconx")
            return
        }

        if WinActive(SemarMsgBox) {
            try {
                if (ControlGetText("Static1", SemarMsgBox) = "Save Bill Success!") {
                    readyforprint := 1
                    Sleep 100
                    SendInput("{NumpadEnter}")
                    break
                }
            }
        }
        Sleep(100)
    }

    teks2 := teks
    hasilAkhir2 := hasilAkhir
    hasilAkhir += bijian + hitungBarisData()
    SimpanHasilPersisten()
    UpdateHUD()

    if (readyforprint == 1) {
        Loop {
            if GetKeyState("Esc", "P") || (A_TickCount - StartTime > MaxTimeout)
                return
            try {
                teks := ControlGetText(fieldNumberAL, classSemarClient)
                if (teks != "" && teks != "0000000000") {
                    SimpanHasilPersisten()
                    UpdateHUD()
                    break
                }
            }
            Sleep(100)
        }

        ; --- TAHAP 3: KLIK PRINT 2 KALI (1 STRUK UTAMA + 1 STRUK REKAP DATA) ---
        Loop 2 {
            cetakKe := A_Index
            tercetak := 0

            Loop {
                if GetKeyState("Esc", "P") || (A_TickCount - StartTime > MaxTimeout)
                    return
                try {
                    if ControlGetEnabled(buttonPrint, classSemarClient) {
                        ControlFocus(buttonPrint, classSemarClient)
                        ControlClick(buttonPrint, classSemarClient)

                        if WinWaitActive("ProgressForm", , 3) {
                            tercetak := 1
                            break
                        }
                    }
                } catch {
                    ; Abaikan error disabled
                }

                if (Mod(A_Index, 20) == 0) {
                    SendInput("{Enter}")
                }
                Sleep(100)
            }

            ; Tunggu render struk ke-1 / ke-2 selesai sebelum lanjut
            if (tercetak = 1) {
                Loop {
                    if (GetKeyState("Esc", "P") || A_TickCount - StartTime > MaxTimeout)
                        return

                    if !WinExist("ProgressForm") {
                        break
                    }
                    Sleep(100)
                }
                Sleep(300)
            }
        }

        readyforprint := 0
        jumlahAL++
        SimpanHasilPersisten()
        UpdateHUD()

        if (hasilAkhir > 3400) {
            CustomTrayTip("SAATNYA ISTIRAHAT KE-DUA", " Kurangi kecepatan! `n Liyane ora kebagian garapan! `n`n " hasilAkhir , 5000)
        }
    }

    ; --- TAHAP 4: LANGSUNG AUDIT, TUNGGU SUKSES, CLEAR ALL (NEW), LALU fungsiTambahan() ---
    if (tercetak = 1) {
        bijian := 0
        if WinExist(classSemarClient) {
            WinActivate(classSemarClient)
            Sleep(300)
            WinWaitActive(classSemarClient)

            if Auditing(false) {
                try {
                    kliknew()
                } catch {
                    Sleep 300
                    kliknew()
                }
                Sleep(150)
                fungsiTambahan()
            }
        }
    }

    UpdateHUD()
    ToolTip(" " hasilAkhir "/" jumlahAL " | " teks "<<`n " hasilAkhir2 "/" (jumlahAL > 0 ? jumlahAL - 1 : 0) " | " teks2, 0, 0)
    SetTimer(() => ToolTip(), -3500)
}

^!V:: SendInput(teks)

Home:: {
    global tercetak
    ControlClick(buttonNew, classSemarClient)
    Sleep(100)
    tungguALkosong()
    ControlFocus(fieldToBranch, classSemarClient)
    tercetak := 0
}

tungguALkosong() {
    loop 20 {
        if (ControlGetText(fieldNumberAL, classSemarClient) = "0000000000") {
            break
        } else {
            Sleep 100
            ControlClick(buttonNew, classSemarClient)
        }
        Sleep 200
    }
}

kliknew() {
    global tercetak
    WinWaitActive(classSemarClient)
    Loop 20 {
        try {
            if (StrLen(ControlGetText(statusSituation, semarProcess)) > 2)
                break
        }
        Sleep 100
    }

    try {
        Sleep(400)
        ControlClick(buttonNew, classSemarClient)
        Sleep(100)
        tungguALkosong()
        ControlFocus(fieldToBranch, classSemarClient)
        tercetak := 0
    } catch {
        Send "{Esc}"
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
    ResetHasilHarian(FormatTime(, "yyyyMMdd"), true)
    ToolTip("COUNTER DI-RESET KE 0", 100, 100)
    SetTimer(() => ToolTip(), -1500)
}

; Alt + H : Help Shortcut
!h:: {
    helpText := "
    (
    === DAFTAR SHORTCUT SEMAR AUTOMATION ===
    [F1]        : Semarang The -> Perhiasan
    [F2]        : Semarang The -> Berlian
    [F3]        : Jalankan fungsiTambahan() (Tab 4x + Memo + Tab)
    [End]       : Save -> Print 2x -> Audit -> New -> fungsiTambahan()
    [Home]      : New / Bersihkan Form
    [NumpadIns] : Audit Manual
    [NumpadDel] : New Audit Manual
    [Ctrl+Alt+V]: Paste Nomor AL Terakhir
    [Alt+S]     : Suspend / Unsuspend Script
    [Alt+R]     : Reset Counter PCS & AL ke 0
    [Alt+H]     : Tampilkan Bantuan Ini
    [F5]        : Reload Script
    [Ctrl+Q]    : FORCE EXIT / KILL Script (Darurat Macet)
    )"
    MsgBox(helpText, "Help Shortcut | by @bayurohmand", "Iconi")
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

hitungBarisData() {
    WinActivate(classSemarClient)
    WinWaitActive(classSemarClient)
    Sleep 20
    Click(A_ScreenWidth / 2, A_ScreenHeight / 2)
    Sleep 20
    A_Clipboard := ""
    Sleep 20
    Send("^a")
    Sleep 80
    Send("^c")

    if !ClipWait(3) {
        ;MsgBox("Gagal mengambil data tabel.")
        return 0
    }

    rawData := A_Clipboard
    matrix := []
    rows := StrSplit(Trim(rawData, "`r`n"), "`n")

    for rowText in rows {
        rowText := Trim(rowText, "`r")
        columns := StrSplit(rowText, "`t")
        matrix.Push(columns)
    }

    A_Clipboard := ""
    return (matrix.Length > 1) ? (matrix.Length - 1) : 0
}
