@echo off
title AllyOptimizer
rem Double-click to start AllyOptimizer. Works from a USB drive: with internet it runs the latest
rem version from GitHub, without internet it runs the files on the drive.
rem Options: -Console (no window, starts straight away)  -Offline (always use the files on the drive)
start "AllyOptimizer" powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0start.ps1" %*
