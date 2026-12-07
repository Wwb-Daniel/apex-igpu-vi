@echo off
title Apex iGPU VI - Preparar Shaders (Solo la primera vez)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch-Apex-iGPU-VI.ps1" -WarmFirst %*
pause
