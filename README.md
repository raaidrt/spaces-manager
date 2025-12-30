# Spaces Manager

A Hammerspoon module for switching between macOS spaces and assigning custom names to them.

# Installation
Follow the [installation instructions](https://www.hammerspoon.org/go/) to install the latest version of 
Hammerspoon in your Mac.

Then, we will run commands to create (if not already created) a `~/.hammerspoon` folder, and place our spaces 
manager in the folder, and make `~/.hammerspoon/init.lua` load the spaces manager module in. 

```bash
mkdir -p ~/.hammerspoon
git clone https://github.com/raaidrt/spaces-manager.git ~/.hammerspoon/spaces-manager
touch ~/.hammerspoon/init.lua
echo "spaces = require('spaces-manager/spaces')" >> ~/.hammerspoon/init.lua
```

## Features

- **Switch Spaces** (`Cmd+Shift+H`): Opens a chooser to quickly switch between spaces
- **Rename Spaces** (`Cmd+Shift+R`): Opens a chooser to select a space, then prompts for a custom name

## Architecture

### Modal Hotkeys

The module uses `hs.hotkey.modal` for both operations. Modal hotkeys provide clean enter/exit semantics:

- When the modal is entered, the trigger hotkey is automatically disabled (preventing re-triggering)
- When the modal is exited, cleanup happens and the hotkey is re-enabled

### Chooser-Based UI

Both operations use `hs.chooser` to display available spaces. The chooser provides:

- Fuzzy search filtering
- Keyboard navigation
- Automatic dismissal on selection or focus loss

### State Management

```
M.spaces_map[screenID][spaceID] = "custom name"
```

Custom space names are stored in a nested table keyed by screen ID and space ID. This structure:

- Supports multiple monitors (each with their own spaces)
- Persists names even if space IDs change across sessions (though names are lost on Hammerspoon reload unless persisted externally)

## Implementation Details

### The Dialog Focus Bug

**Problem**: After dismissing `hs.dialog.textPrompt()`, the next chooser that opens gets immediately cancelled (~300ms after appearing). This affects both the switch chooser (when opened after renaming) and the rename chooser (when renaming a second time).

**Root Cause**: When the dialog is shown, it activates Hammerspoon. When the dialog is dismissed, macOS has a deferred behavior where it attempts to return focus to the previously active application. This focus-stealing is triggered when a new window (the chooser) appears, causing the chooser to lose focus approximately 300ms after being shown. Since `hs.chooser` auto-dismisses on focus loss, the chooser cancels with a `nil` choice.

**Solution**: Both modals detect spurious cancellations by checking if the chooser was cancelled within 500ms of being shown (too fast for deliberate user action). When detected, the chooser is re-shown after a brief delay, by which point the focus-stealing behavior has completed.

```lua
if not choice and elapsed < DIALOG_FOCUS_SETTLE_TIME and not hasRetried then
  hasRetried = true
  hs.timer.doAfter(0.05, function()
    if modalActive and chooser then
      chooser:show()
    end
  end)
  return
end
```

### Safety Guards

1. **Modal Active Flags**: The `switchModalActive` and `renameModalActive` flags prevent the re-shown chooser from appearing if the user has already exited the modal (e.g., by pressing Escape during the brief delay).

2. **Nil Checks on Exit**: The `exited()` functions check if the chooser exists before deleting, handling cases where the modal is exited before the chooser was created.

### Building Space Choices

The `buildSpaceChoices()` helper consolidates the logic for building the chooser's choice list:

- Iterates all spaces across all screens
- Prefers custom names from `spaces_map` over Mission Control names
- Optionally includes `screenID` in the choice (needed for rename, not for switch)

## Module Interface

The module returns a table with the following fields:

| Field | Type | Description |
|-------|------|-------------|
| `modal` | hs.hotkey.modal | The switch spaces modal |
| `rename_modal` | hs.hotkey.modal | The rename spaces modal |
| `spaces_map` | table | Custom space names (can be persisted externally) |
| `chooser` | hs.chooser | Current switch chooser (if active) |
| `rename_chooser` | hs.chooser | Current rename chooser (if active) |

## Potential Enhancements

- **Persistence**: Save `spaces_map` to a JSON file and reload on startup
- **Space Indicators**: Show which space is currently active in the chooser
- **Multi-monitor Support**: Group spaces by monitor in the chooser UI
- **Subtext**: Display the original Mission Control name as subtext when a custom name is set
