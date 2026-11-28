require "import"
import "android.widget.*"
import "android.view.*"
import "android.net.ConnectivityManager"
import "android.content.Context"
import "java.io.File"
import "java.io.FileOutputStream"
import "java.io.BufferedReader"
import "java.io.InputStreamReader"
import "java.lang.StringBuilder"
import "java.net.URL"
import "java.net.HttpURLConnection"
import "com.androlua.*"

local updater = {}

-- Current Local Version Settings
updater.CURRENT_VERSION_CODE = 1
updater.CURRENT_VERSION_NAME = "1.0"

-- GitHub Raw Endpoints
updater.RAW_BASE_URL = "https://raw.githubusercontent.com/mindtechofficialworld/archive-lens-/main/"
updater.VERSION_URL = updater.RAW_BASE_URL .. "version.json"

-- Destination Directory on Device
updater.INSTALL_DIR = "/storage/emulated/0/解说/Tools/Archive lens/"

-- Check Active Internet Connection (Mobile Data or Wi-Fi)
function updater.isInternetAvailable()
  local isConnected = false
  pcall(function()
    local ctx = activity or this
    local cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE)
    local netInfo = cm.getActiveNetworkInfo()
    if netInfo and netInfo.isConnected() then
      isConnected = true
    end
  end)
  return isConnected
end

-- Fetch text from URL using Java HttpURLConnection and Http helpers
local function fetchUrlText(urlStr)
  local errors = {}

  -- Method 1: Java URL + HttpURLConnection
  local okJava, resJava = pcall(function()
    local u = URL(urlStr)
    local conn = u.openConnection()
    conn.setConnectTimeout(10000)
    conn.setReadTimeout(10000)
    conn.setInstanceFollowRedirects(true)
    conn.setRequestMethod("GET")
    conn.setRequestProperty("User-Agent", "Mozilla/5.0 (Android)")
    conn.setRequestProperty("Cache-Control", "no-cache")
    conn.connect()

    local code = conn.getResponseCode()
    if code == 200 then
      local ins = conn.getInputStream()
      local reader = BufferedReader(InputStreamReader(ins, "UTF-8"))
      local sb = StringBuilder()
      local line = reader.readLine()
      while line ~= nil do
        sb.append(line):append("\n")
        line = reader.readLine()
      end
      reader.close()
      ins.close()
      conn.disconnect()
      return tostring(sb.toString())
    else
      conn.disconnect()
      error("HTTP_" .. tostring(code))
    end
  end)

  if okJava and resJava and tostring(resJava) ~= "" then
    return tostring(resJava), nil
  elseif not okJava then
    table.insert(errors, "Java:" .. tostring(resJava))
  end

  -- Method 2: Http.get
  local okHttp1, resHttp1 = pcall(function()
    if Http and type(Http.get) == "function" then
      return Http.get(urlStr, nil)
    end
    return nil
  end)
  if okHttp1 and resHttp1 then
    if type(resHttp1) == "table" then
      local text = resHttp1.body or resHttp1.content or resHttp1.text or resHttp1[2]
      if text and tostring(text) ~= "" then
        return tostring(text), nil
      end
    elseif type(resHttp1) == "string" and resHttp1 ~= "" then
      return resHttp1, nil
    end
  elseif not okHttp1 then
    table.insert(errors, "Http:" .. tostring(resHttp1))
  end

  -- Method 3: http.get
  local okHttp2, resHttp2 = pcall(function()
    local h = rawget(_G, "http")
    if h and type(h.get) == "function" then
      return h.get(urlStr, nil)
    end
    return nil
  end)
  if okHttp2 and resHttp2 then
    if type(resHttp2) == "table" then
      local text = resHttp2.body or resHttp2.content or resHttp2.text or resHttp2[2]
      if text and tostring(text) ~= "" then
        return tostring(text), nil
      end
    elseif type(resHttp2) == "string" and resHttp2 ~= "" then
      return resHttp2, nil
    end
  elseif not okHttp2 then
    table.insert(errors, "http:" .. tostring(resHttp2))
  end

  return nil, table.concat(errors, " | ")
end

-- Execute actual update download
function updater.performUpdate(fileList, newVersionName)
  local progressDlg = LuaDialog(activity or this)
  progressDlg.setTitle("Updating Archive Lens")
  progressDlg.setMessage("Downloading updated files from GitHub...\nPlease wait.")
  progressDlg.setCancelable(false)
  progressDlg.show()

  local total = #fileList
  local downloadedCount = 0

  for _, fileName in ipairs(fileList) do
    local fileUrl = updater.RAW_BASE_URL .. fileName
    local localDest = updater.INSTALL_DIR .. fileName
    local fileText = fetchUrlText(fileUrl)

    if fileText then
      local okWrite = pcall(function()
        local outFile = File(localDest)
        local parentDir = outFile.getParentFile()
        if parentDir and not parentDir.exists() then
          parentDir.mkdirs()
        end
        local fos = FileOutputStream(outFile)
        local strClass = luajava.bindClass("java.lang.String")(fileText)
        fos.write(strClass.getBytes("UTF-8"))
        fos.flush()
        fos.close()
      end)
      if okWrite then
        downloadedCount = downloadedCount + 1
      end
    end
  end

  if progressDlg then
    pcall(function() progressDlg.dismiss() end)
  end

  if downloadedCount == total and total > 0 then
    local d = LuaDialog(activity or this)
    d.setTitle("Update Successful")
    d.setMessage("Archive Lens has been updated to version " .. tostring(newVersionName) .. " successfully!\n\nPlease close and reopen the tool to apply changes.")
    d.setButton("OK", function() d.dismiss() end)
    d.show()
  else
    Toast.makeText(activity or this, "Update failed or incomplete (" .. downloadedCount .. "/" .. total .. " files)", Toast.LENGTH_LONG).show()
  end
end

-- Parse basic JSON fields without external libraries
local function parseJson(raw)
  if not raw then return nil end
  local code = raw:match('"version_code"%s*:%s*(%d+)')
  local name = raw:match('"version_name"%s*:%s*"([^"]+)"')
  local cl = raw:match('"changelog"%s*:%s*"([^"]+)"')
  if cl then cl = cl:gsub("\\n", "\n") end

  local files = {}
  local filesBlock = raw:match('"files"%s*:%s*%[(.-)%]')
  if filesBlock then
    for f in filesBlock:gmatch('"([^"]+)"') do
      table.insert(files, f)
    end
  end

  if code and name then
    return {
      version_code = tonumber(code),
      version_name = name,
      changelog = cl or "No details available.",
      files = files
    }
  end
  return nil
end

-- Prompt Dialog for Automatic Startup Update
local function promptUpdate(updateInfo)
  local d = LuaDialog(activity or this)
  d.setTitle("Update Available (v" .. updateInfo.version_name .. ")")

  local layout = {
    LinearLayout,
    orientation = "vertical",
    padding = "16dp",
    {
      TextView,
      text = "A new version of Archive Lens is available!\n\nChangelog:\n" .. updateInfo.changelog,
      textSize = "14sp",
      focusable = true,
      layout_marginBottom = "14dp"
    }
  }

  d.setView(loadlayout(layout))
  d.setPositiveButton("Update Now", function()
    d.dismiss()
    local filesToDownload = updateInfo.files
    if #filesToDownload == 0 then
      filesToDownload = { "main.lua", "utils.lua", "about.lua", "browser.lua", "file_ops.lua", "viewer.lua", "updater.lua" }
    end
    updater.performUpdate(filesToDownload, updateInfo.version_name)
  end)

  d.setNegativeButton("Later", function()
    d.dismiss()
  end)

  d.show()
end

-- Check for update at Startup (Silent if offline)
function updater.checkForUpdateAsync()
  if not updater.isInternetAvailable() then
    return
  end

  local rawJson = fetchUrlText(updater.VERSION_URL)
  if rawJson then
    local info = parseJson(rawJson)
    if info and info.version_code and info.version_code > updater.CURRENT_VERSION_CODE then
      promptUpdate(info)
    end
  end
end

-- Manual Check For Update (Called from About & Support Button)
function updater.manualCheckForUpdate(callback)
  if not updater.isInternetAvailable() then
    if callback then callback("no_internet", nil) end
    return
  end

  local checkingDlg = LuaDialog(activity or this)
  checkingDlg.setTitle("Checking for Updates")
  checkingDlg.setMessage("Connecting to GitHub server...\nPlease wait.")
  checkingDlg.setCancelable(false)
  checkingDlg.show()

  local rawJson, fetchErr = fetchUrlText(updater.VERSION_URL)

  if checkingDlg then
    pcall(function() checkingDlg.dismiss() end)
  end

  if not rawJson then
    if fetchErr and fetchErr ~= "" then
      Toast.makeText(activity or this, tostring(fetchErr), Toast.LENGTH_LONG).show()
    end
    if callback then callback("error", nil) end
    return
  end

  local info = parseJson(rawJson)
  if not info or not info.version_code then
    Toast.makeText(activity or this, "Invalid JSON format", Toast.LENGTH_LONG).show()
    if callback then callback("error", nil) end
    return
  end

  if info.version_code > updater.CURRENT_VERSION_CODE then
    if callback then callback("update_available", info) end
  else
    if callback then callback("up_to_date", info) end
  end
end

return updater
