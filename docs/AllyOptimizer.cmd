@echo off
title AllyOptimizer
rem Opens the AllyOptimizer window (downloads the latest version from GitHub).
powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://raw.githubusercontent.com/LuscyPierson/AllyOptimizer/main/install.ps1 | iex"
