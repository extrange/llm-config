@echo off
llama-server.exe ^
  --host 0.0.0.0 --port 8080 ^
  --log-colors on ^
  --log-verbosity 4 ^
  --metrics ^
  --models-max 1 ^
  --models-preset "%~dp0muse-glimmer.ini"
