on run argv
  set argc to (count of argv)

  -- Backward compatible:
  --   Old call: osascript resize-mac.applescript <w> <h> <x> <y>
  --   New call: osascript resize-mac.applescript <appName> <w> <h> <x> <y>
  if argc is 4 then
    set appName to "Visual Studio Code"
    set w to (item 1 of argv) as integer
    set h to (item 2 of argv) as integer
    set x to (item 3 of argv) as integer
    set y to (item 4 of argv) as integer
  else
    set appName to (item 1 of argv) as text
    set w to (item 2 of argv) as integer
    set h to (item 3 of argv) as integer
    set x to (item 4 of argv) as integer
    set y to (item 5 of argv) as integer
  end if

  try
    tell application appName
      activate
      delay 0.05
    end tell
  on error
    -- Fallback: if the host passes a different name than the macOS process name,
    -- try "Visual Studio Code" as a sensible default.
    set appName to "Visual Studio Code"
    tell application appName
      activate
      delay 0.05
    end tell
  end try

  tell application "System Events"
    tell application process appName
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
