require "import"
import "android.widget.*"
import "android.view.*"
import "android.net.ConnectivityManager"
import "android.content.Context"
import "java.io.File"
import "java.io.FileOutputStream"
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
  local ok, res = pcall(function()
    local ctx = activity or this
    local cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE)
    local netInfo = cm.getActiveNetworkInfo()
    return netInfo ~= nil and netInfo.isConnected()
  end)
  return ok and res == true
end

-- Simple & reliable URL text reader
local function fetchUrlText(urlStr)
  -- 1) Try Http.get if available
  local ok1, r1 = pcall(function()
    if Http and Http.get then
      local out = Http.get(urlStr, nil)
      if type(out) == "table" then
        return out.body or out.content or out.text or out[2]
      elseif type(out) == "string" then
        return out
      end
    end
  end)
  if ok1 and r1 and tostring(r1) ~= "" then
    return tostring(r1)
  end

  -- 2) Try Java URL stream
  local ok2, r2 = pcall(function()
    local URL = luajava.bindClass("java.net.URL")
    local Scanner = luajava.bindClass("java.util.Scanner")
    local u = URL(urlStr)
    local conn = u.openConnection()
    conn.setConnectTimeout(8000)
    conn.setReadTimeout(8000)
    conn.connect()
    if conn.getResponseCode() == 200 then
      local sc = Scanner(conn.getInputStream(), "UTF-8").useDelimiter("\\A")
      local text = sc.hasNext() and tostring(sc.next()) or nil
      sc.close()
      conn.disconnect()
      return text
    end
    conn.disconnect()
  end)
  if ok2 and r2 and tostring(r2) ~= "" then
    return tostring(r2)
  end

  return nil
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

  local rawJson = fetchUrlText(updater.VERSION_URL)

  if checkingDlg then
    pcall(function() checkingDlg.dismiss() end)
  end

  if not rawJson then
    if callback then callback("error", nil) end
    return
  end

  local info = parseJson(rawJson)
  if not info or not info.version_code then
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
