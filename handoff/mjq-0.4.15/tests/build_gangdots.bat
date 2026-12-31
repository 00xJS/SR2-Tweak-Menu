@echo off
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars32.bat" >nul
cl /nologo /W3 /O2 /MT /I"C:\Users\User\Documents\Codex\2026-11-09\x20\work\finish-all\upstream\host" "C:\Users\User\Documents\Codex\2026-11-09\x20\work\finish-all\tests\test_gangdots.c" /Fe:"C:\Users\User\Documents\Codex\2026-11-09\x20\work\finish-all\tests\test_gangdots.exe"
