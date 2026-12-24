; Copyright (c) 2026 Harith Alammash
; Build after "dotnet build src -c Release -f net48", see README. Paths in EXE and OUT are relative to this folder.
; Installs for the current user only, so Windows does not ask for an administrator.
Unicode true
!include MUI2.nsh
!include LogicLib.nsh
!include x64.nsh

Name "Mayki"
OutFile "${OUT}"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\Mayki"
SetCompressor /SOLID lzma
ManifestDPIAware true
BrandingText "Mayki ${VERSION}  -  Harith Alammash"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Mayki"
!define RUNKEY "Software\Microsoft\Windows\CurrentVersion\Run"

VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=0 "ProductName" "Mayki"
VIAddVersionKey /LANG=0 "FileDescription" "Mayki setup"
VIAddVersionKey /LANG=0 "CompanyName" "Harith Alammash"
VIAddVersionKey /LANG=0 "LegalCopyright" "Copyright (c) 2026 Harith Alammash"
VIAddVersionKey /LANG=0 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=0 "ProductVersion" "${VERSION}"

!define MUI_ICON "../src/mayki.ico"
!define MUI_UNICON "../src/mayki.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "side.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "side.bmp"
!define MUI_FINISHPAGE_RUN "$INSTDIR\Mayki.exe"
!define MUI_FINISHPAGE_SHOWREADME ""
!define MUI_FINISHPAGE_SHOWREADME_NOTCHECKED
!define MUI_FINISHPAGE_SHOWREADME_TEXT "$(Startup)"
!define MUI_FINISHPAGE_SHOWREADME_FUNCTION StartWithWindows
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

; The first one is used when Windows runs in a language that is not listed.
!macro Lang name startup dotnet
  !insertmacro MUI_LANGUAGE "${name}"
  LangString Startup ${LANG_${name}} "${startup}"
  LangString NeedDotNet ${LANG_${name}} "${dotnet}"
!macroend
!insertmacro Lang English "Start Mayki with Windows" "Mayki needs .NET Framework 4.8. Install it with Windows Update, then run this setup again."
!insertmacro Lang Arabic "تشغيل مايكي مع ويندوز" "يحتاج مايكي إلى .NET Framework 4.8. ثبّته من تحديثات ويندوز ثم شغّل هذا الملف مرة أخرى."
!insertmacro Lang French "Démarrer Mayki avec Windows" "Mayki nécessite .NET Framework 4.8. Installez-le avec Windows Update, puis relancez ce programme."
!insertmacro Lang Spanish "Iniciar Mayki con Windows" "Mayki necesita .NET Framework 4.8. Instálelo con Windows Update y vuelva a ejecutar este programa."
!insertmacro Lang German "Mayki mit Windows starten" "Mayki benötigt .NET Framework 4.8. Installieren Sie es über Windows Update und starten Sie dieses Setup erneut."
!insertmacro Lang PortugueseBR "Iniciar o Mayki com o Windows" "O Mayki precisa do .NET Framework 4.8. Instale-o pelo Windows Update e execute este programa novamente."
!insertmacro Lang Turkish "Mayki'yi Windows ile başlat" "Mayki için .NET Framework 4.8 gerekir. Windows Update ile yükleyip bu kurulumu yeniden çalıştırın."
!insertmacro Lang Russian "Запускать Mayki вместе с Windows" "Для Mayki нужен .NET Framework 4.8. Установите его через Центр обновления Windows и запустите установку снова."
!insertmacro Lang Hindi "Windows के साथ Mayki शुरू करें" "Mayki को .NET Framework 4.8 चाहिए। Windows Update से इंस्टॉल करें, फिर यह सेटअप दोबारा चलाएँ।"
!insertmacro Lang Indonesian "Mulai Mayki bersama Windows" "Mayki memerlukan .NET Framework 4.8. Pasang lewat Windows Update, lalu jalankan penyiapan ini lagi."
!insertmacro Lang SimpChinese "随 Windows 启动 Mayki" "Mayki 需要 .NET Framework 4.8。请通过 Windows 更新安装，然后重新运行此安装程序。"

Function .onInit
  SetRegView 64
  ReadRegDWORD $0 HKLM "SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full" "Release"
  ${If} $0 < 528040
    MessageBox MB_ICONSTOP "$(NeedDotNet)" /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
FunctionEnd

Function StartWithWindows
  WriteRegStr HKCU "${RUNKEY}" "Mayki" '"$INSTDIR\Mayki.exe"'
FunctionEnd

; Asks a running Mayki to close, then makes sure it did: its file can't be replaced while it runs.
!macro CloseMayki exe
  nsExec::Exec /TIMEOUT=5000 '"${exe}" --quit'
  Pop $0
  Sleep 700
  nsExec::Exec /TIMEOUT=5000 '"$SYSDIR\taskkill.exe" /F /IM Mayki.exe'
  Pop $0
  Sleep 300
!macroend

Section
  InitPluginsDir
  File "/oname=$PLUGINSDIR\closer.exe" "${EXE}"
  !insertmacro CloseMayki "$PLUGINSDIR\closer.exe"
  SetOutPath "$INSTDIR"
  File "/oname=Mayki.exe" "${EXE}"
  File "/oname=LICENSE.txt" "../LICENSE"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Mayki.lnk" "$INSTDIR\Mayki.exe" "" "$INSTDIR\Mayki.exe" 0

  WriteRegStr HKCU "${UNKEY}" "DisplayName" "Mayki"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "Harith Alammash"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\Mayki.exe"
  WriteRegStr HKCU "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${UNKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKCU "${UNKEY}" "EstimatedSize" 300
  WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
SectionEnd

Function un.onInit
  SetRegView 64
FunctionEnd

Section "Uninstall"
  !insertmacro CloseMayki "$INSTDIR\Mayki.exe"
  Delete "$INSTDIR\Mayki.exe"
  Delete "$INSTDIR\LICENSE.txt"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\Mayki.lnk"
  Delete "$APPDATA\Mayki\settings.txt"
  RMDir "$APPDATA\Mayki"
  DeleteRegValue HKCU "${RUNKEY}" "Mayki"
  DeleteRegKey HKCU "${UNKEY}"
SectionEnd
