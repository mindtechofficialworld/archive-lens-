require "import"
import "android.widget.*"
import "android.view.*"
import "android.net.ConnectivityManager"
import "android.content.Context"
import "java.io.File"
import "java.io.FileOutputStream"
import "java.net.HttpURLConnection"
import "java.net.URL"
import "com.androlua.*"

local updater = {}

-- Current Local Version Settings (On GitHub release package: 1 / "1.0" so older users upgrade to 2 / "1.1")
updater.CURRENT_VERSION_CODE = 1
updater.CURRENT_VERSION_NAME = "1.0"

-- GitHub Raw Endpoints
updater.RAW_BASE_URL = "https://raw.githubusercontent.com/mindtechofficialworld/archive-lens-/main/"
updater.VERSION_URL = updater.RAW_BASE_URL .. "version.txt"

-- Destination Directory on Device
updater.INSTALL_DIR = "/storage/emulated/0/解说/Tools/Archive lens/"

-- Ensure tool directory is in Lua package.path
pcall(function()
  local dirPath = updater.INSTALL_DIR:gsub("/+$", "")
  local extraPaths = dirPath .. "/?.lua;" .. dirPath .. "/?/init.lua;"
  if not tostring(package.path):find(dirPath, 1, true) then
    package.path = extraPaths .. tostring(package.path)
  end
end)

local function cleanFileName(name)
  local s = tostring(name or "")
  s = s:gsub("\226\128\139", "")
  s = s:gsub("^%s+", ""):gsub("%s+$", "")
  return s
end

local function withCacheBust(url)
  local sep = url:find("?", 1, true) and "&" or "?"
  return url .. sep .. "t=" .. tostring(os.time())
end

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

-- Execute actual update download in thread
function updater.performUpdate(fileList, newVersionName)
  local progressDlg = LuaDialog(activity or this)
  progressDlg.setTitle("Updating Archive Lens")
  progressDlg.setMessage("Downloading updated files from GitHub...\nPlease wait.")
  progressDlg.setCancelable(false)
  progressDlg.show()

  local cleanedList = {}
  for _, f in ipairs(fileList or {}) do
    local cf = cleanFileName(f)
    if cf ~= "" then
      table.insert(cleanedList, cf)
    end
  end
  if #cleanedList == 0 then
    cleanedList = { "main.lua", "utils.lua", "about.lua", "browser.lua", "file_ops.lua", "viewer.lua", "updater.lua" }
  end

  local fileListStr = table.concat(cleanedList, ",")

  thread(function(filesStr, rawBase, installDir, pDlg, vName)
    require "import"
    import "java.io.File"
    import "java.io.FileOutputStream"
    import "java.net.URL"
    import "android.widget.Toast"

    local function stripZwsp(str)
      return tostring(str or ""):gsub("\226\128\139", ""):gsub("^%s+", ""):gsub("%s+$", "")
    end

    local function bustUrl(uStr)
      local sep = uStr:find("?", 1, true) and "&" or "?"
      return uStr .. sep .. "t=" .. tostring(os.time())
    end

    local files = {}
    for f in tostring(filesStr):gmatch("[^,]+") do
      local cf = stripZwsp(f)
      if cf ~= "" then
        table.insert(files, cf)
      end
    end

    local total = #files
    local downloadedCount = 0
    local failedList = ""

    for _, fileName in ipairs(files) do
      local fileUrl = bustUrl(rawBase .. fileName)
      local localDest = installDir .. fileName

      local ok = false
      local lastInfo = "unknown"
      for attempt = 1, 2 do
        if not ok then
          local callOk, callErr = pcall(function()
            local u = URL(fileUrl)
            local conn = u.openConnection()
            conn.setConnectTimeout(15000)
            conn.setReadTimeout(15000)
            conn.setUseCaches(false)
            conn.connect()

            local rc = conn.getResponseCode()
            lastInfo = "HTTP " .. tostring(rc)
            if rc == 200 then
              local ins = conn.getInputStream()
              local outFile = File(localDest)
              local parentDir = outFile.getParentFile()
              if parentDir and not parentDir.exists() then
                parentDir.mkdirs()
              end
              local fos = FileOutputStream(outFile)
              local buf = byte[8192]
              local len = ins.read(buf)
              while len ~= -1 do
                fos.write(buf, 0, len)
                len = ins.read(buf)
              end
              fos.flush()
              fos.close()
              ins.close()
              ok = true
            end
            conn.disconnect()
          end)
          if not callOk then
            lastInfo = tostring(callErr):sub(1, 120)
          end
        end
      end

      if ok then
        downloadedCount = downloadedCount + 1
      else
        failedList = failedList .. fileName .. " -> " .. lastInfo .. "\n"
      end
    end

    call("onUpdateFinished", downloadedCount, total, vName, failedList)
  end, fileListStr, updater.RAW_BASE_URL, updater.INSTALL_DIR, progressDlg, newVersionName)

  function onUpdateFinished(count, total, vName, failedList)
    if progressDlg then pcall(function() progressDlg.dismiss() end) end
    if count == total and total > 0 then
      local d = LuaDialog(activity or this)
      d.setTitle("Update Successful")
      d.setMessage("Archive Lens has been updated to version " .. tostring(vName) .. " successfully!\n\nPlease close and reopen the tool to apply changes.")
      d.setPositiveButton("OK", function() d.dismiss() end)
      d.show()
    else
      local d = LuaDialog(activity or this)
      d.setTitle("Update failed or incomplete (" .. tostring(count) .. "/" .. tostring(total) .. " files)")
      d.setMessage("These files could not be downloaded:\n\n" .. tostring(failedList))
      d.setPositiveButton("OK", function() d.dismiss() end)
      d.show()
    end
  end
end

-- Parse key=value fields from version.txt without external libraries
local function parseJson(raw)
  if not raw then return nil end
  raw = raw:gsub("^\239\187\191", "")

  local data = {}
  for line in raw:gmatch("[^\r\n]+") do
    local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    if k then data[k] = v end
  end

  local code = data["version_code"] and data["version_code"]:match("(%d+)")
  local name = data["version_name"]
  local cl = data["changelog"]
  if cl then cl = cl:gsub("\\n", "\n") end

  local files = {}
  if data["files"] then
    for f in data["files"]:gmatch("[^,]+") do
      f = cleanFileName(f)
      if f ~= "" then
        table.insert(files, f)
      end
    end
  end

  if code and name and name ~= "" then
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

-- Asynchronous Background Check at Startup (Silent if offline)
function updater.checkForUpdateAsync()
  if not updater.isInternetAvailable() then
    return
  end

  local targetUrl = withCacheBust(updater.VERSION_URL)

  thread(function(versionUrl)
    require "import"
    import "java.net.URL"
    local raw = nil
    pcall(function()
      local u = URL(versionUrl)
      local conn = u.openConnection()
      conn.setConnectTimeout(4000)
      conn.setReadTimeout(4000)
      conn.setUseCaches(false)
      conn.setRequestMethod("GET")
      conn.connect()
      if conn.getResponseCode() == 200 then
        local ins = conn.getInputStream()
        local reader = luajava.bindClass("java.io.BufferedReader")(luajava.bindClass("java.io.InputStreamReader")(ins, "UTF-8"))
        local sb = luajava.bindClass("java.lang.StringBuilder")()
        local line = reader.readLine()
        while line ~= nil do
          sb.append(line)
          sb.append("\n")
          line = reader.readLine()
        end
        reader.close()
        ins.close()
        raw = tostring(sb.toString())
      end
      conn.disconnect()
    end)

    if raw then
      call("onVersionReceived", raw)
    end
  end, targetUrl)

  function onVersionReceived(rawJson)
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

  local targetUrl = withCacheBust(updater.VERSION_URL)

  thread(function(versionUrl)
    require "import"
    import "java.net.URL"
    local raw = nil
    pcall(function()
      local u = URL(versionUrl)
      local conn = u.openConnection()
      conn.setConnectTimeout(5000)
      conn.setReadTimeout(5000)
      conn.setUseCaches(false)
      conn.setRequestMethod("GET")
      conn.connect()
      if conn.getResponseCode() == 200 then
        local ins = conn.getInputStream()
        local reader = luajava.bindClass("java.io.BufferedReader")(luajava.bindClass("java.io.InputStreamReader")(ins, "UTF-8"))
        local sb = luajava.bindClass("java.lang.StringBuilder")()
        local line = reader.readLine()
        while line ~= nil do
          sb.append(line)
          sb.append("\n")
          line = reader.readLine()
        end
        reader.close()
        ins.close()
        raw = tostring(sb.toString())
      end
      conn.disconnect()
    end)

    call("onManualCheckFinished", raw)
  end, targetUrl)

  function onManualCheckFinished(rawJson)
    if checkingDlg then pcall(function() checkingDlg.dismiss() end) end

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
end

return updater
