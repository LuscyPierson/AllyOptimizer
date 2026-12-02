@echo off
title AllyOptimizer
rem Double-click this file to run AllyOptimizer (runs Main.ps1 as Administrator).
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Main.ps1"
