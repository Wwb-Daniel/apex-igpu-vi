@echo off
title Apex iGPU VI v1.0.0 - Ryzen 7 5700G / Vega 8 (2 GB VRAM, Sin FG)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Launch-Apex-iGPU-VI.ps1" %*
if errorlevel 1 pause
