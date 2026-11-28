require "import"
import "android.widget.*"
import "java.io.File"
import "java.io.FileOutputStream"
import "java.io.InputStream"
import "com.androlua.*"

local utils = {}

-- Standard Message Dialog
function utils.showMessage(title, message, callback)
  local d = LuaDialog()
  d.setTitle(title)
  d.setMessage(tostring(message))
  d.setButton("OK", function()
    d.dismiss()
    if callback then callback() end
  end)
  d.show()
end

-- Format File Size
function utils.formatSize(size)
  size = tonumber(size) or 0
  if size < 1024 then
    return size .. " bytes"
  elseif size < 1024 * 1024 then
    return string.format("%.2f KB", size / 1024)
  elseif size < 1024 * 1024 * 1024 then
    return string.format("%.2f MB", size / (1024 * 1024))
  else
    return string.format("%.2f GB", size / (1024 * 1024 * 1024))
  end
end

-- Supported archive extensions
function utils.isSupportedArchive(path)
  local lower = tostring(path):lower()

  if lower:match("%.zip$") or
     lower:match("%.jar$") or
     lower:match("%.apk$") or
     lower:match("%.7z$") or
     lower:match("%.tar$") or
     lower:match("%.gz$") or
     lower:match("%.bz2$") or
     lower:match("%.xz$") or
     lower:match("%.ar$") or
     lower:match("%.arj$") or
     lower:match("%.cpio$") or
     lower:match("%.rar$") or
     lower:match("%.rar5$") or
     lower:match("%.cab$") or
     lower:match("%.iso$") or
     lower:match("%.zst$") then
    return true
  end

  return false
end

-- Get display name from URI
function utils.getDisplayName(uri, ctx)
  local name = nil

  pcall(function()
    local cursor = ctx.getContentResolver().query(uri, nil, nil, nil, nil)
    if cursor then
      local idx = cursor.getColumnIndex("_display_name")
      if idx >= 0 and cursor.moveToFirst() then
        name = tostring(cursor.getString(idx))
      end
      cursor.close()
    end
  end)

  if not name then
    name = tostring(uri)
  end

  return name
end

-- Convert URI to local path
function utils.uriToPath(uri, ctx)
  local uriStr = tostring(uri)

  if uriStr:match("externalstorage") then
    local DocumentsContract = luajava.bindClass("android.provider.DocumentsContract")
    local docId = tostring(DocumentsContract.getDocumentId(uri))
    local vol, rest = docId:match("^(.-):(.*)$")
    if vol == "primary" then
      return "/storage/emulated/0/" .. rest
    end
  end

  local ins = ctx.getContentResolver().openInputStream(uri)
  local tmp = File(ctx.getCacheDir(), "temp_selected_archive")
  local out = FileOutputStream(tmp)
  local buf = byte[8192]
  local n = ins.read(buf)

  while n ~= -1 do
    if n > 0 then
      out.write(buf, 0, n)
    end
    n = ins.read(buf)
  end

  out.close()
  ins.close()

  return tostring(tmp.getAbsolutePath())
end

return utils
