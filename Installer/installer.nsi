!include "MUI2.nsh"

!define APP_NAME "Expense Manager"
!define APP_VERSION "1.0"
!define COMPANY_NAME "Arbab Bros"
!define INSTALL_DIR "$PROGRAMFILES\${COMPANY_NAME}\${APP_NAME}"

Name "${APP_NAME} ${APP_VERSION}"
OutFile "MyFlutterAppInstaller.exe"
InstallDir "${INSTALL_DIR}"

Page directory
Page instfiles
UninstPage uninstConfirm
UninstPage instfiles

Section "Install"
  SetOutPath "$INSTDIR"
  File /r "D:\My project\expense_manager\build\windows\x64\runner\Release\*.*"

  ; Create Start Menu shortcut
  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\YourApp.exe"

  ; Create Desktop shortcut
  CreateShortCut "$DESKTOP\${APP_NAME}.lnk" "$INSTDIR\YourApp.exe"

SectionEnd

Section "Uninstall"
  RMDir /r "$INSTDIR"
  Delete "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk"
  RMDir "$SMPROGRAMS\${APP_NAME}"
  Delete "$DESKTOP\${APP_NAME}.lnk"
SectionEnd
