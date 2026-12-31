@echo off
setlocal
rxvm "%~dp0t2.rxbin" -a %*
exit /b %errorlevel%
