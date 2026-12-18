@echo off
if "%~2"=="" (
  x64\Release\kml2gpx.exe "%~1"
) else (
  x64\Release\kml2gpx.exe "%~1" "%~2"
)
