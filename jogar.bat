@echo off
cd /d "%~dp0"
if "%GODOT%"=="" set GODOT=godot
rem Importa sempre: depois de um git pull o Godot precisa conhecer as classes novas
echo Importando recursos...
"%GODOT%" --headless --path . --import
"%GODOT%" --path .
