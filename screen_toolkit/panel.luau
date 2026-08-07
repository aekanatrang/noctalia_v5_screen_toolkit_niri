--!nonstrict
local status = { state = "idle", elapsed = 0 }
local AUDIO = { "None", "System", "Microphone", "Both" }
local AUDIO_VALUES = { "none", "system", "microphone", "both" }
local audioMode = "system"
local showCursor = noctalia.getConfig("show_cursor") == true
local dataDir = noctalia.pluginDataDir()
local preferencesFile = if dataDir ~= nil then `{dataDir}/preferences.json` else nil
local reviewFile = if dataDir ~= nil then `{dataDir}/review.json` else nil

if preferencesFile ~= nil then
  local saved = noctalia.readFile(preferencesFile)
  if saved ~= nil then
    local decoded = noctalia.json.decode(saved)
    if type(decoded) == "table" then
      if table.find(AUDIO_VALUES, decoded.audio) then audioMode = decoded.audio end
      if type(decoded.cursor) == "boolean" then showCursor = decoded.cursor end
    end
  end
end

local function audioIndex()
  return (table.find(AUDIO_VALUES, audioMode) or 2) - 1
end

local function savePreferences()
  local preferences = { audio = audioMode, cursor = showCursor }
  noctalia.state.set("preferences", preferences)
  if preferencesFile ~= nil then
    local encoded = noctalia.json.encode(preferences, true)
    if encoded ~= nil then noctalia.writeFile(preferencesFile, encoded) end
  end
end

local function send(event, payload)
  panel.close()
  noctalia.state.set("command", { event = event, payload = payload })
end

local function modeButtons(prefix)
  local names = if prefix == "screenshot"
    then { "onScreenshotFull", "onScreenshotWindow", "onScreenshotRegion" }
    else { "onRecordFull", "onRecordWindow", "onRecordRegion" }
  return ui.row({ gap = 8 }, {
    ui.button({ text = "Full", onClick = names[1], flexGrow = 1 }),
    ui.button({ text = "Window", onClick = names[2], flexGrow = 1 }),
    ui.button({ text = "Rectangle", onClick = names[3], flexGrow = 1 }),
  })
end

local function render()
  local state = status.state or "idle"
  local body
  if state == "review" then
    body = ui.column({ gap = 12 }, {
      ui.label({ text = status.summary or "Recording ready", color = "on_surface_variant" }),
      ui.image({ path = status.thumbnail or "", width = 384, height = 216, fit = "contain" }),
      ui.row({ gap = 8 }, {
        ui.button({ text = "Play", onClick = "onReviewPlay", flexGrow = 1 }),
        ui.button({ text = "Save", onClick = "onReviewSave", flexGrow = 1 }),
        ui.button({ text = "Copy", onClick = "onReviewCopy", flexGrow = 1 }),
      }),
      ui.row({ gap = 8 }, {
        ui.button({ text = "Save & Copy", onClick = "onReviewSaveCopy", flexGrow = 1 }),
        ui.button({ text = "Discard", onClick = "onReviewDiscard", flexGrow = 1 }),
      }),
    })
  elseif state == "recording" or state == "finalizing" then
    body = ui.column({ gap = 12 }, {
      ui.label({ text = state == "recording" and "Recording in progress" or "Finalizing MP4…", color = state == "recording" and "error" or "primary" }),
      ui.button({ text = "Stop recording", onClick = "onRecordStop", enabled = state == "recording" }),
    })
  else
    body = ui.column({ gap = 20 }, {
      ui.column({ gap = 8 }, {
        ui.label({ text = "Screenshot", fontSize = 16, fontWeight = "bold" }),
        modeButtons("screenshot"),
      }),
      ui.column({ gap = 8 }, {
        ui.label({ text = "Recording", fontSize = 16, fontWeight = "bold" }),
        ui.label({ text = "Audio", color = "on_surface_variant" }),
        ui.select({ options = AUDIO, selectedIndex = audioIndex(), onChange = "onAudioChanged" }),
        ui.row({ gap = 12, align = "center" }, {
          ui.toggle({ checked = showCursor, onChange = "onCursorChanged" }),
          ui.label({ text = "Show cursor" }),
        }),
        modeButtons("record"),
      }),
      ui.label({ text = status.message or "", color = "error" }),
    })
  end

  panel.render(ui.column({ flexGrow = 1, gap = 16 }, {
    ui.row({ align = "center", justify = "space_between" }, {
      ui.label({ text = "Screen Toolkit", fontSize = 18, fontWeight = "bold" }),
      ui.button({ glyph = "close", onClick = "onCloseClicked" }),
    }),
    ui.scroll({ flexGrow = 1 }, { body }),
  }))
end

function onOpen(_context)
  local currentStatus = noctalia.state.get("status")
  if type(currentStatus) == "table" then status = currentStatus end
  if reviewFile ~= nil and (status.state == nil or status.state == "idle" or status.state == "review") then
    local savedReview = noctalia.readFile(reviewFile)
    if savedReview ~= nil then
      local info = noctalia.json.decode(savedReview)
      if type(info) == "table" and type(info.path) == "string" then
        status = {
          state = "review",
          thumbnail = info.thumbnail,
          summary = info.summary,
          path = info.path,
        }
      end
    end
  end
  render()
  if status.state == nil or status.state == "idle" or status.state == "review" then
    noctalia.state.set("command", { event = "recover", payload = "" })
  end
end
function onCloseClicked() panel.close() end
function onScreenshotFull() send("screenshot", "full") end
function onScreenshotWindow() send("screenshot", "window") end
function onScreenshotRegion() send("screenshot", "region") end
function onRecordFull() send("record", "full") end
function onRecordWindow() send("record", "window") end
function onRecordRegion() send("record", "region") end
function onRecordStop() send("record-stop", "") end
function onReviewPlay() send("review", "play") end
function onReviewSave() send("review", "save") end
function onReviewCopy() send("review", "copy") end
function onReviewSaveCopy() send("review", "save-copy") end
function onReviewDiscard() send("review", "discard") end

function onAudioChanged(index, _text)
  audioMode = AUDIO_VALUES[(tonumber(index) or 0) + 1] or "system"
  savePreferences()
  render()
end

function onCursorChanged(value)
  showCursor = value == "true"
  savePreferences()
  render()
end

noctalia.state.watch("status", function(nextStatus)
  if type(nextStatus) == "table" then status = nextStatus end
  render()
end)
