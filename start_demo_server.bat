@echo off
chcp 65001 >nul
title Playtime Guard - Mock PS4 Server
cd /d "%~dp0"
echo Starting the mock Playtime Guard service (testing only)...
echo.
python tool\mock_ps4_server.py --pin 1122
echo.
echo Server stopped.
pause
