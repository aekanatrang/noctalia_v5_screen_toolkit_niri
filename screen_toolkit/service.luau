--!nonstrict
noctalia.setUpdateInterval(1000)

local state = "idle"
local startedAt = 0
local pending = false
local helper = `{noctalia.pluginDir()}/screen-toolkit`
local dataDir = noctalia.pluginDataDir()
local preferencesFile = if dataDir ~= nil then `{dataDir}/preferences.json` else nil
local preferences = {
  audio = "system",
  cursor = noctalia.getConfig("show_cursor") == true,
}
local recoveryChecked = false

if preferencesFile ~= nil then
  local saved = noctalia.readFile(preferencesFile)
  if saved ~= nil then
    local decoded = noctalia.json.decode(saved)
    if type(decoded) == "table" then
      if table.find({ "none", "system", "microphone", "both" }, decoded.audio) then preferences.audio = decoded.audio end
      if type(decoded.cursor) == "boolean" then preferences.cursor = decoded.cursor end
    end
  end
end

local function quote(value)
  return "'" .. tostring(value):gsub("'", [["'"']]) .. "'"
end

local function publish(extra)
  local value = extra or {}
  value.state = state
  if state == "recording" then value.elapsed = math.max(0, os.time() - startedAt) end
  noctalia.state.set("status", value)
end

local function fail(message)
  state = "idle"
  pending = false
  publish({ message = message })
  noctalia.notifyError("Screen Toolkit", message)
end

local function run(action, args, callback, timeout)
  if pending then return end
  pending = true
  local command = `{quote(helper)} {action}`
  for _, value in args or {} do command ..= ` {quote(value)}` end
  noctalia.runAsync(command, function(result)
    pending = false
    callback(result)
  end, timeout or 60000)
end

local function configPath(key, fallback)
  local value = noctalia.getConfig(key)
  return if type(value) == "string" and value ~= "" then value else fallback
end

local function screenshot(mode)
  if state ~= "idle" then return end
  if mode == "window" then
    noctalia.notify("Screen Toolkit", "Click a highlighted window")
  else
    state = "selecting"
    publish()
  end
  run("screenshot", { mode, configPath("screenshot_directory", "~/Pictures/Screenshots") }, function(result)
    if result.exitCode == 0 or result.exitCode == 130 then
      state = "idle"
      publish()
    else
      fail(noctalia.string.trim(result.stderr) or "Screenshot failed")
    end
  end)
end

local function startRecording(mode)
  if state ~= "idle" then return end
  if mode == "window" then
    noctalia.notify("Screen Toolkit", "Click a highlighted window")
  else
    state = "selecting"
    publish()
  end
  run("record-start", { mode, preferences.audio, preferences.cursor and "yes" or "no" }, function(result)
    if result.exitCode == 0 then
      state = "recording"
      startedAt = os.time()
      publish()
      noctalia.notify("Screen Toolkit", "Recording started")
    elseif result.exitCode == 130 then
      state = "idle"
      publish()
    else
      fail(noctalia.string.trim(result.stderr) or "Recording failed to start")
    end
  end)
end

local function stopRecording()
  if state ~= "recording" then return end
  state = "finalizing"
  publish()
  run("record-stop", {}, function(result)
    if result.exitCode ~= 0 then
      fail(noctalia.string.trim(result.stderr) or "Could not finalize recording")
      return
    end
    local info, err = noctalia.json.decode(result.stdout)
    if err ~= nil or type(info) ~= "table" then
      fail("Recording finalized, but review metadata could not be read")
      return
    end
    state = "review"
    publish({ thumbnail = info.thumbnail, summary = info.summary, path = info.path })
    noctalia.togglePanel("ball/screen_toolkit:panel")
  end)
end

local function review(action)
  run("review", { action, configPath("recording_directory", "~/Videos/Recordings") }, function(result)
    if result.exitCode ~= 0 then
      fail(noctalia.string.trim(result.stderr) or "Review action failed")
      return
    end
    if action ~= "play" and action ~= "copy" then
      state = "idle"
      publish()
    end
  end)
end

local function recoverReview()
  if state ~= "idle" and state ~= "review" then return end
  run("review-info", {}, function(result)
    if result.exitCode ~= 0 then return end
    local info = noctalia.json.decode(result.stdout)
    if type(info) ~= "table" then return end
    state = "review"
    publish({ thumbnail = info.thumbnail, summary = info.summary, path = info.path })
  end)
end

local function dispatch(event, payload)
  if event == "screenshot" then screenshot(payload)
  elseif event == "record" then startRecording(payload)
  elseif event == "record-stop" then stopRecording()
  elseif event == "review" then review(payload)
  elseif event == "recover" then recoverReview()
  else fail(`Unknown command: {event}`) end
end

function onIpc(event, payload) dispatch(event, payload) end

function update()
  if not recoveryChecked then
    recoveryChecked = true
    noctalia.runAsync(`{quote(helper)} review-info`, function(result)
      if result.exitCode ~= 0 or state ~= "idle" then return end
      local info = noctalia.json.decode(result.stdout)
      if type(info) ~= "table" then return end
      state = "review"
      publish({ thumbnail = info.thumbnail, summary = info.summary, path = info.path })
    end, 60000)
  end
  if state == "recording" then publish() end
end

noctalia.state.watch("command", function(command)
  if type(command) == "table" then dispatch(command.event, command.payload) end
end)

noctalia.state.watch("preferences", function(nextPreferences)
  if type(nextPreferences) ~= "table" then return end
  if table.find({ "none", "system", "microphone", "both" }, nextPreferences.audio) then
    preferences.audio = nextPreferences.audio
  end
  if type(nextPreferences.cursor) == "boolean" then preferences.cursor = nextPreferences.cursor end
  if preferencesFile ~= nil then
    local encoded = noctalia.json.encode(preferences, true)
    if encoded ~= nil then noctalia.writeFile(preferencesFile, encoded) end
  end
end)

publish()
