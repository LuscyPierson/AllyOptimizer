@echo off
title AllyOptimizer
rem Double-click this file to open the AllyOptimizer window (one Optimize button).
cd /d "%~dp0"
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0AllyOptimizerGui.ps1"
