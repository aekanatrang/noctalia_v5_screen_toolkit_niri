--!nonstrict
local status = { state = "idle", elapsed = 0 }

local function draw(nextStatus)
  if type(nextStatus) == "table" then status = nextStatus end
  local state = status.state or "idle"
  if state == "recording" then
    local seconds = tonumber(status.elapsed) or 0
    barWidget.setGlyph("video")
    barWidget.setGlyphColor("error")
    barWidget.setColor("error")
    barWidget.setText(string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60))
  elseif state == "finalizing" then
    barWidget.setGlyph("loader")
    barWidget.setGlyphColor("primary")
    barWidget.setText("Finalizing")
  elseif state == "review" then
    barWidget.setGlyph("circle-check")
    barWidget.setGlyphColor("primary")
    barWidget.setText("Review")
  elseif state == "selecting" then
    barWidget.setGlyph("focus-2")
    barWidget.setGlyphColor("primary")
    barWidget.setText("Select")
  else
    barWidget.setGlyph("camera")
    barWidget.setGlyphColor("on_surface")
    barWidget.setText("")
  end
  barWidget.setTooltip(status.message or "Screen Toolkit")
end

function onClick()
  if status.state == "recording" then
    noctalia.state.set("command", { event = "record-stop" })
  else
    noctalia.togglePanel("ball/screen_toolkit:panel")
  end
end

draw(noctalia.state.get("status"))
noctalia.state.watch("status", draw)
