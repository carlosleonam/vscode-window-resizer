on run argv
  set w to (item 1 of argv) as integer
  set h to (item 2 of argv) as integer
  set x to (item 3 of argv) as integer
  set y to (item 4 of argv) as integer

  tell application "Visual Studio Code"
    activate
    delay 0.05
  end tell

  tell application "System Events"
    tell application process "Visual Studio Code"
      if (count of windows) is 0 then return
      set theWindow to front window

      try
        -- exit full screen if needed by sending ^⌘F (standard toggle)
        -- You can comment this out if you don’t want it.
        keystroke "f" using {control down, command down}
        delay 0.05
      end try

      set position of theWindow to {x, y}
      set size of theWindow to {w, h}
    end tell
  end tell
end run
