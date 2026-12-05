; ============================================
; Inno Setup Script — E-Rapor Darul Kholidin
; ============================================
; Installer EXE yang membungkus folder portable.
;
; Cara pakai:
;   1. Jalankan build.ps1 terlebih dahulu
;   2. Install Inno Setup dari https://jrsoftware.org/isinfo.php
;   3. Buka file ini di Inno Setup Compiler
;   4. Klik Build → Compile
;   5. Hasil installer ada di build\installer\

[Setup]
AppName=E-Rapor Darul Kholidin
AppVersion=1.0
AppPublisher=Ponpes Darul Kholidin
DefaultDirName={autopf}\E-Rapor Darul Kholidin
DefaultGroupName=E-Rapor Darul Kholidin
OutputDir=installer
OutputBaseFilename=ERapor-DarulKholidin-Setup
Compression=lzma2/ultra64
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
UninstallDisplayName=E-Rapor Darul Kholidin

[Files]
Source: "dist\erapor-portable\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autodesktop}\E-Rapor Darul Kholidin"; Filename: "{app}\start.bat"; WorkingDir: "{app}"; Comment: "Jalankan E-Rapor Darul Kholidin"
Name: "{group}\E-Rapor Darul Kholidin"; Filename: "{app}\start.bat"; WorkingDir: "{app}"
Name: "{group}\Hentikan Server E-Rapor"; Filename: "{app}\stop.bat"; WorkingDir: "{app}"
Name: "{group}\Uninstall E-Rapor"; Filename: "{uninstallexe}"

[Run]
Filename: "{app}\start.bat"; Description: "Jalankan E-Rapor sekarang"; Flags: nowait postinstall skipifsilent shellexec

[UninstallRun]
Filename: "{app}\stop.bat"; Parameters: "auto"; Flags: runhidden waituntilterminated
