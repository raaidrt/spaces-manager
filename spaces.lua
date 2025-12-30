--------------------------------------------------------------------------------
-- Spaces Manager
-- Switch between macOS spaces and assign custom names to them
--------------------------------------------------------------------------------

local M = {}

--------------------------------------------------------------------------------
-- Configuration
--------------------------------------------------------------------------------

local HOTKEY_SWITCH = { 'cmd', 'shift', 'h' }
local HOTKEY_RENAME = { 'cmd', 'shift', 'r' }

-- Delay (ms) to wait after a dialog closes before showing a chooser.
-- This works around macOS's deferred "return focus to previous app" behavior.
local DIALOG_FOCUS_SETTLE_TIME = 500

--------------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------------

-- Custom names for spaces: spaces_map[screenID][spaceID] = "custom name"
M.spaces_map = {}

-- Track if the switch modal is active (for re-show safety)
local switchModalActive = false

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

-- Build the list of space choices for the chooser
local function buildSpaceChoices(includeScreenID)
  local spaces = hs.spaces.allSpaces()
  local missionControlNames = hs.spaces.missionControlSpaceNames()
  local choices = {}

  for screenID, spaceIDs in pairs(spaces) do
    for _, spaceID in ipairs(spaceIDs) do
      local customName = M.spaces_map[screenID] and M.spaces_map[screenID][spaceID]
      local displayName = customName or missionControlNames[screenID][spaceID]

      local choice = {
        text = displayName,
        spaceID = spaceID,
      }

      if includeScreenID then
        choice.screenID = screenID
      end

      table.insert(choices, choice)
    end
  end

  return choices
end

--------------------------------------------------------------------------------
-- Switch Spaces Modal (Cmd+Shift+H)
--------------------------------------------------------------------------------

local switchModal = hs.hotkey.modal.new(HOTKEY_SWITCH[1] .. '-' .. HOTKEY_SWITCH[2], HOTKEY_SWITCH[3])
M.modal = switchModal

function switchModal:exited()
  switchModalActive = false
  if M.chooser then
    M.chooser:delete()
    M.chooser = nil
  end
end

function switchModal:entered()
  switchModalActive = true

  local showTime = hs.timer.absoluteTime()
  local hasRetried = false

  M.chooser = hs.chooser.new(function(choice)
    if not switchModalActive then return end

    local elapsed = (hs.timer.absoluteTime() - showTime) / 1000000 -- ms

    -- Detect spurious cancellation caused by macOS focus-stealing after dialog dismissal.
    -- If cancelled within 500ms of showing (too fast for user action), re-show the chooser.
    if not choice and elapsed < DIALOG_FOCUS_SETTLE_TIME and not hasRetried then
      hasRetried = true
      hs.timer.doAfter(0.05, function()
        if switchModalActive and M.chooser then
          showTime = hs.timer.absoluteTime()
          M.chooser:show()
        end
      end)
      return
    end

    if choice then
      hs.spaces.gotoSpace(choice.spaceID)
    end
    switchModal:exit()
  end)

  M.chooser:choices(buildSpaceChoices(false))
  M.chooser:show()
end

--------------------------------------------------------------------------------
-- Rename Spaces Modal (Cmd+Shift+R)
--------------------------------------------------------------------------------

local renameModal = hs.hotkey.modal.new(HOTKEY_RENAME[1] .. '-' .. HOTKEY_RENAME[2], HOTKEY_RENAME[3])
local renameModalActive = false
M.rename_modal = renameModal

function renameModal:exited()
  renameModalActive = false
  if M.rename_chooser then
    M.rename_chooser:delete()
    M.rename_chooser = nil
  end
end

function renameModal:entered()
  renameModalActive = true

  local showTime = hs.timer.absoluteTime()
  local hasRetried = false

  M.rename_chooser = hs.chooser.new(function(choice)
    if not renameModalActive then return end

    local elapsed = (hs.timer.absoluteTime() - showTime) / 1000000 -- ms

    -- Detect spurious cancellation caused by macOS focus-stealing after dialog dismissal.
    -- If cancelled within 500ms of showing (too fast for user action), re-show the chooser.
    if not choice and elapsed < DIALOG_FOCUS_SETTLE_TIME and not hasRetried then
      hasRetried = true
      hs.timer.doAfter(0.05, function()
        if renameModalActive and M.rename_chooser then
          showTime = hs.timer.absoluteTime()
          M.rename_chooser:show()
        end
      end)
      return
    end

    if choice then
      local _, newName = hs.dialog.textPrompt("Rename Space", "New Name for Space:")

      if newName and newName ~= "" then
        if not M.spaces_map[choice.screenID] then
          M.spaces_map[choice.screenID] = {}
        end
        M.spaces_map[choice.screenID][choice.spaceID] = newName
      end
    end

    renameModal:exit()
  end)

  M.rename_chooser:choices(buildSpaceChoices(true))
  M.rename_chooser:show()
end

--------------------------------------------------------------------------------

return M
