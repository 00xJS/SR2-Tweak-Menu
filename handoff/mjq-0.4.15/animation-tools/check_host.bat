@echo off
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars32.bat" >nul
cd /d "%~dp0"
cl /nologo /W4 /O2 /MT /TC /c /I"C:\Users\User\Documents\SR-ModWork\sr2\upstream\third_party\lua-5.4.9\src" compile_host.c
