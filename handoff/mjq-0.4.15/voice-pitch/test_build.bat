@echo off
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars32.bat" >nul 2>nul
if errorlevel 1 exit /b 1
cd /d "%~dp0"
cl /nologo /W3 /TC /Gy /I"C:\Users\User\Documents\SR-ModWork\sr2\upstream\third_party\lua-5.4.9\src" test_voice_bank.c /Fe:test_voice_bank.exe /Fo:test_voice_bank.obj /link /OPT:REF
if errorlevel 1 exit /b 1
test_voice_bank.exe
