@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"

echo Starting Lex Universalis...
python "%~dp0tests\lex.py" run
set "EXIT_CODE=%ERRORLEVEL%"
if not "%EXIT_CODE%"=="0" (
    echo.
    echo 启动失败（退出码：%EXIT_CODE%）。
    pause
)
exit /b %EXIT_CODE%