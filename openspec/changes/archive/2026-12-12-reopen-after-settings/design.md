# Design
The quit request is an Apple event, and its sender is known. If the sender is System Settings or one of its privacy extensions, the existing `reopenAfterExit` helper is started before quitting. Any other quit (menu, logout, `run.sh`) is left alone. If macOS does reopen the app as well, `open` finds it running and only brings the setup window forward.
