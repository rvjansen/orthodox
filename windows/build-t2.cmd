@echo off
setlocal
pushd "%~dp0.." || exit /b 1
if not exist build mkdir build
set "src=src\terminal"
copy /b /y %src%\console.crexx+%src%\files.crexx+%src%\t2-files.crexx+%src%\t2-keys.crexx+%src%\t2-search.crexx+%src%\t2-screen.crexx+%src%\t2-edit.crexx+%src%\t2-main.crexx build\t2.crexx >nul || goto failed
cd build
rxc t2.crexx || goto failed
rxas t2.rxas || goto failed
copy /y ..\windows\t2.cmd t2.cmd >nul || goto failed
popd
exit /b 0
:failed
popd
exit /b 1
