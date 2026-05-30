' Launch CCX directly in hidden mode (no console window)
Dim shell: Set shell = CreateObject("Wscript.Shell")
shell.CurrentDirectory = "{{CCX_DIR}}"
shell.Run """{{CCX_DIR}}\ccx-windows-amd64.exe""", 0, False
