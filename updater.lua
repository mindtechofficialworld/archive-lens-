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
updater.VERSION_URL = updater.RAW_BASE_URL .. "version.txt"

-- Destination Directory on Device
updater.INSTALL_DIR = "/storage/emulated/0/解说/Tools/Archive lens/"

-- Check Active Internet Connection (Mobile Data or Wi-Fi)
function updater.isInternetAvailable()
  local ok, res = pcall(function()
    local ctx = activity or this
    local cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE)
    local netInfo = cm.getActiveNetworkInfo()
    return netInfo ~= nil and netInfo.isConnected()
  end)
  return ok and res == true
end

local function extractHttpBody(resp)
  if not resp then return nil end
  if type(resp) == "table" then
    local body = resp.body or resp.content or resp.text or resp.html or resp[2]
    if body and tostring(body) ~= "" then
      return tostring(body)
    end
  elseif type(resp) == "string" and resp ~= "" then
    return resp
  end
  return nil
end

-- Fetch text from URL
local function fetchUrlText(urlStr)
  local reasons = {}

  local ok1, r1 = pcall(function()
    if Http and type(Http.get) == "function" then
      return Http.get(urlStr, nil)
    end
    return nil
  end)
  if ok1 and r1 then
    local b1 = extractHttpBody(r1)
    if b1 and b1 ~= "" then
      return b1, nil
    end
  elseif not ok1 and r1 then
    table.insert(reasons, "Http:" .. tostring(r1))
  end

  local ok2, r2 = pcall(function()
    local h = rawget(_G, "http")
    if h and type(h.get) == "function" then
      return h.get(urlStr, nil)
    end
    return nil
  end)
  if ok2 and r2 then
    local b2 = extractHttpBody(r2)
    if b2 and b2 ~= "" then
      return b2, nil
    end
  elseif not ok2 and r2 then
    table.insert(reasons, "http:" .. tostring(r2))
  end

  local ok3, r3 = pcall(function()
    local u = URL(urlStr)
    local conn = u.openConnection()
    conn.setConnectTimeout(10000)
    conn.setReadTimeout(10000)
    conn.setInstanceFollowRedirects(true)
    conn.setRequestMethod("GET")
    conn.setRequestProperty("User-Agent", "Mozilla/5.0 (Android)")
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
      error("Code_" .. tostring(code))
    end
  end)

  if ok3 and r3 and tostring(r3) ~= "" then
    return tostring(r3), nil
  elseif not ok3 and r3 then
    table.insert(reasons, "URL:" .. tostring(r3))
  end

  return nil, (#reasons > 0 and table.concat(reasons, " | ") or "Empty response")
end

-- Parse text format (key=value) or JSON format
local function parseUpdateData(raw)
  if not raw then return nil end

  local code = raw:match('"version_code"%s*:%s*(%d+)') or raw:match("version_code%s*=%s*(%d+)")
  local name = raw:match('"version_name"%s*:%s*"([^"]+)"') or raw:match("version_name%s*=%s*([^\r\n]+)")
  local cl = raw:match('"changelog"%s*:%s*"([^"]+)"') or raw:match("changelog%s*=%s*([^\r\n]+)")
  if cl then
    cl = cl:gsub("\\n", "\n"):gsub("^%s+", ""):gsub("%s+$", "")
  end

  local files = {}
  local filesBlock = raw:match('"files"%s*:%s*%[(.-)%]')
  if filesBlock then
    for f in filesBlock:gmatch('"([^"]+)"') do
      table.insert(files, f)
    end
  else
    local filesLine = raw:match("files%s*=%s*([^\r\n]+)")
    if filesLine then
      for f in filesLine:gmatch("[^,%s]+") do
        table.insert(files, f)
      end
    end
  end

  if code and name then
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    return {
      version_code = tonumber(code),
      version_name = name,
      changelog = cl or "No details available.",
      files = files
    }
  end
  return nil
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

-- Prompt Dialog for Update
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
  d.setButton("Update Now", function()
    d.dismiss()
    local filesToDownload = updateInfo.files
    if #filesToDownload == 0 then
      filesToDownload = { "main.lua", "utils.lua", "about.lua", "browser.lua", "file_ops.lua", "viewer.lua", "updater.lua" }
    end
    updater.performUpdate(filesToDownload, updateInfo.version_name)
  end)

  d.setNeutralButton("Later", function()
    d.dismiss()
  end)

  d.show()
end

-- Check for update at Startup (Silent if offline)
function updater.checkForUpdateAsync()
  if not updater.isInternetAvailable() then
    return
  end

  local rawData = fetchUrlText(updater.VERSION_URL)
  if rawData then
    local info = parseUpdateData(rawData)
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

  local rawData, errMsg = fetchUrlText(updater.VERSION_URL)

  if checkingDlg then
    pcall(function() checkingDlg.dismiss() end)
  end

  if not rawData then
    if errMsg and errMsg ~= "" then
      Toast.makeText(activity or this, tostring(errMsg), Toast.LENGTH_LONG).show()
    end
    if callback then callback("error", nil) end
    return
  end

  local info = parseUpdateData(rawData)
  if not info or not info.version_code then
    Toast.makeText(activity or this, "Invalid version format", Toast.LENGTH_LONG).show()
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
