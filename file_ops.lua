require "import"
import "android.widget.*"
import "android.view.*"
import "android.content.Intent"
import "android.net.Uri"
import "android.media.MediaScannerConnection"
import "java.io.File"
import "java.io.FileOutputStream"
import "java.io.InputStream"
import "java.util.zip.ZipFile"
import "java.util.zip.ZipOutputStream"
import "java.util.zip.ZipEntry"
import "java.util.ArrayList"
import "com.androlua.*"

local file_ops = {}
local utils = require "utils"

-- Variables for Save As operation
local saveAsArchivePath = nil
local saveAsCurrentList = nil
local saveAsOnSuccessCallback = nil

-- Open single file with system apps (Open With)
function file_ops.openSingleFile(archivePath, entryName)
  local ok, err = pcall(function()
    local zf = ZipFile(archivePath)
    local entry = zf.getEntry(entryName)

    if not entry or entry.isDirectory() then
      zf.close()
      utils.showMessage("Open File", "This entry cannot be opened.")
      return
    end

    local previewDir = File("/storage/emulated/0/Download/Archive Lens/temp_preview")
    if not previewDir.exists() then
      previewDir.mkdirs()
    end

    local fileName = File(entryName).getName()
    local outFile = File(previewDir, fileName)

    local ins = zf.getInputStream(entry)
    local out = FileOutputStream(outFile)
    local buf = byte[8192]
    local len = ins.read(buf)

    while len > 0 do
      out.write(buf, 0, len)
      len = ins.read(buf)
    end

    out.close()
    ins.close()
    zf.close()

    local ctx = activity or this
    pcall(function()
      MediaScannerConnection.scanFile(ctx, {tostring(outFile.getAbsolutePath())}, nil, nil)
    end)

    local uri = Uri.fromFile(outFile)
    local intent = Intent(Intent.ACTION_VIEW)
    
    local MimeTypeMap = luajava.bindClass("android.webkit.MimeTypeMap")
    local extension = fileName:match("%.([^%.]+)$")
    local mimeType = "*/*"

    if extension then
      local guessedType = MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension:lower())
      if guessedType then
        mimeType = tostring(guessedType)
      end
    end

    intent.setDataAndType(uri, mimeType)
    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    intent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

    local chooser = Intent.createChooser(intent, "Open With")
    chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    ctx.startActivity(chooser)
  end)

  if not ok then
    utils.showMessage(
      "Open File Failed",
      "The file could not be opened. A compatible app may not be installed.\n\nDetails: " .. tostring(err)
    )
  end
end

-- Share selected files via Android Share Dialog
function file_ops.shareSelectedFiles(archivePath, itemsList)
  local ok, err = pcall(function()
    local ctx = activity or this
    local previewDir = File("/storage/emulated/0/Download/Archive Lens/temp_preview")
    if not previewDir.exists() then
      previewDir.mkdirs()
    end

    local zf = ZipFile(archivePath)
    local uris = ArrayList()
    local buf = byte[8192]

    for _, item in ipairs(itemsList) do
      if item.selected then
        if item.isDir then
          local folderPrefix = item.folderPath or (item.name .. "/")
          local entries = zf.entries()
          while entries.hasMoreElements() do
            local e = entries.nextElement()
            local ename = tostring(e.getName())
            if ename:sub(1, #folderPrefix) == folderPrefix and not e.isDirectory() then
              local outFile = File(previewDir, File(ename).getName())
              local ins = zf.getInputStream(e)
              local out = FileOutputStream(outFile)
              local len = ins.read(buf)
              while len > 0 do
                out.write(buf, 0, len)
                len = ins.read(buf)
              end
              out.close()
              ins.close()
              uris.add(Uri.fromFile(outFile))
            end
          end
        else
          local entryPath = item.fullPath or item.name
          local entry = zf.getEntry(entryPath)
          if entry then
            local outFile = File(previewDir, File(item.name).getName())
            local ins = zf.getInputStream(entry)
            local out = FileOutputStream(outFile)
            local len = ins.read(buf)
            while len > 0 do
              out.write(buf, 0, len)
              len = ins.read(buf)
            end
            out.close()
            ins.close()
            uris.add(Uri.fromFile(outFile))
          end
        end
      end
    end
    zf.close()

    if uris.size() == 0 then
      local intent = Intent(Intent.ACTION_SEND)
      intent.setType("*/*")
      intent.putExtra(Intent.EXTRA_STREAM, Uri.fromFile(File(archivePath)))
      intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      local chooser = Intent.createChooser(intent, "Share Archive")
      chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      ctx.startActivity(chooser)
      return
    end

    local intent
    if uris.size() == 1 then
      intent = Intent(Intent.ACTION_SEND)
      intent.setType("*/*")
      intent.putExtra(Intent.EXTRA_STREAM, uris.get(0))
    else
      intent = Intent(Intent.ACTION_SEND_MULTIPLE)
      intent.setType("*/*")
      intent.putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
    end
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)

    local chooser = Intent.createChooser(intent, "Share Files")
    chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    ctx.startActivity(chooser)
  end)

  if not ok then
    utils.showMessage("Share Error", "Could not share files: " .. tostring(err))
  end
end

-- Extract selected files to chosen folder (Save As or Default Extract)
function file_ops.extractSelectedFilesTo(archivePath, itemsList, targetDirPath, callback)
  local ok, err = pcall(function()
    local zf = ZipFile(archivePath)
    local destDir = File(targetDirPath)
    if not destDir.exists() then
      destDir.mkdirs()
    end

    local buf = byte[8192]

    for _, item in ipairs(itemsList) do
      if item.selected and item.name ~= "Archive is empty." and item.name ~= "No result found." then
        local entryPath = item.fullPath or item.folderPath or item.name
        
        if item.isDir then
          local folderPrefix = item.folderPath or (entryPath .. "/")
          local entries = zf.entries()
          while entries.hasMoreElements() do
            local e = entries.nextElement()
            local ename = tostring(e.getName())
            if ename:sub(1, #folderPrefix) == folderPrefix then
              local outFile = File(destDir, ename)
              if e.isDirectory() then
                if not outFile.exists() then outFile.mkdirs() end
              else
                local parent = outFile.getParentFile()
                if parent and not parent.exists() then parent.mkdirs() end
                local ins = zf.getInputStream(e)
                local out = FileOutputStream(outFile)
                local len = ins.read(buf)
                while len > 0 do
                  out.write(buf, 0, len)
                  len = ins.read(buf)
                end
                out.close()
                ins.close()
              end
            end
          end
        else
          local entry = zf.getEntry(entryPath)
          if entry then
            local outFile = File(destDir, item.name)
            local parentFolder = outFile.getParentFile()
            if parentFolder and not parentFolder.exists() then
              parentFolder.mkdirs()
            end

            local ins = zf.getInputStream(entry)
            local out = FileOutputStream(outFile)
            local len = ins.read(buf)
            while len > 0 do
              out.write(buf, 0, len)
              len = ins.read(buf)
            end
            out.close()
            ins.close()
          end
        end
      end
    end

    zf.close()

    pcall(function()
      local ctx = activity or this
      MediaScannerConnection.scanFile(ctx, {tostring(destDir.getAbsolutePath())}, nil, nil)
    end)

    return tostring(destDir.getAbsolutePath())
  end)

  if ok then
    utils.showMessage(
      "Extract Success",
      "Selected files saved successfully to:\n" .. tostring(err),
      callback
    )
  else
    utils.showMessage(
      "Extraction Failed",
      "Could not save files:\n" .. tostring(err),
      callback
    )
  end
end

-- Convert Tree URI from default file manager to local storage path
local function treeUriToPath(uri)
  local path = nil
  pcall(function()
    local DocumentsContract = luajava.bindClass("android.provider.DocumentsContract")
    local docId = tostring(DocumentsContract.getTreeDocumentId(uri))
    local vol, rest = docId:match("^(.-):(.*)$")
    if vol == "primary" then
      if rest and rest ~= "" then
        path = "/storage/emulated/0/" .. rest
      else
        path = "/storage/emulated/0"
      end
    end
  end)
  if path then return path end

  pcall(function()
    local decoded = Uri.decode(tostring(uri))
    local vol, rest = decoded:match("tree/([^:]+):?(.*)$")
    if vol == "primary" then
      if rest and rest ~= "" then
        path = "/storage/emulated/0/" .. rest
      else
        path = "/storage/emulated/0"
      end
    end
  end)
  if path then return path end

  return "/storage/emulated/0/Download"
end

-- Start Save As System Folder Picker
function file_ops.startSaveAs(archivePath, currentList, callback)
  saveAsArchivePath = archivePath
  saveAsCurrentList = currentList
  saveAsOnSuccessCallback = callback

  local Intent = luajava.bindClass("android.content.Intent")
  local intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
  intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
  intent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)

  local ctx = activity or this
  local ok, err = pcall(function()
    ctx.startActivityForResult(intent, 4412)
  end)

  if not ok then
    utils.showMessage(
      "File Manager",
      "Could not open default file manager:\n" .. tostring(err)
    )
  end
end

-- Handle Result from Save As Picker (Request Code 4412)
function file_ops.handleFolderPickerResult(treeUri)
  if treeUri and saveAsArchivePath and saveAsCurrentList then
    local targetFolder = treeUriToPath(treeUri)
    file_ops.extractSelectedFilesTo(saveAsArchivePath, saveAsCurrentList, targetFolder, function()
      if saveAsOnSuccessCallback then
        saveAsOnSuccessCallback()
      end
    end)
  end
end

-- Safely rename an entry or folder inside the archive
function file_ops.renameZipEntry(archivePath, oldName, newName, isDir, callback)
  local ok, err = pcall(function()
    local srcFile = File(archivePath)
    local tmpFile = File(archivePath .. ".tmp")

    local zf = ZipFile(archivePath)
    local entries = zf.entries()
    local zos = ZipOutputStream(FileOutputStream(tmpFile))
    local buf = byte[8192]

    while entries.hasMoreElements() do
      local entry = entries.nextElement()
      local ename = entry.getName()
      local targetName = ename

      if isDir then
        if ename:sub(1, #oldName) == oldName then
          targetName = newName .. ename:sub(#oldName + 1)
        end
      else
        if ename == oldName then
          targetName = newName
        end
      end

      local newEntry = ZipEntry(targetName)
      zos.putNextEntry(newEntry)
      if not entry.isDirectory() then
        local ins = zf.getInputStream(entry)
        local len = ins.read(buf)
        while len > 0 do
          zos.write(buf, 0, len)
          len = ins.read(buf)
        end
        ins.close()
      end
      zos.closeEntry()
    end
    zf.close()
    zos.close()

    srcFile.delete()
    tmpFile.renameTo(srcFile)
  end)

  if ok then
    utils.showMessage("Success", "Renamed successfully.", callback)
  else
    utils.showMessage("Rename Failed", "Could not rename:\n" .. tostring(err), callback)
  end
end

-- Rename dialog box (Handles both files and folders)
function file_ops.showRenameDialog(archivePath, oldFullName, isDir, callback)
  local rawName = oldFullName
  if isDir and rawName:sub(-1) == "/" then
    rawName = rawName:sub(1, -2)
  end

  local oldDisplayName = File(rawName).getName()
  local dirPrefix = ""
  local lastSlash = rawName:match("^(.*)/[^/]+$")
  if lastSlash then
    dirPrefix = lastSlash .. "/"
  end

  local baseName = oldDisplayName
  local ext = ""

  if not isDir then
    local b, e = oldDisplayName:match("^(.*)%.([^%.]+)$")
    if b and b ~= "" then
      baseName = b
      ext = e
    end
  end

  local renDlg = LuaDialog()
  renDlg.setTitle(isDir and "Rename Folder" or "Rename File")

  local renLayout = {
    LinearLayout,
    orientation = "vertical",
    padding = "16dp",
    layout_width = "match_parent",
    layout_height = "wrap_content",
    {
      TextView,
      text = (not isDir and ext ~= "") and ("Enter name (." .. ext .. " will be preserved):") or "Enter name:",
      textSize = "13sp",
      layout_marginBottom = "6dp"
    },
    {
      EditText,
      id = "ren_input",
      text = baseName,
      singleLine = true,
      layout_width = "match_parent",
      layout_height = "wrap_content"
    }
  }

  renDlg.setView(loadlayout(renLayout))

  renDlg.setButton("Rename", function()
    local newBaseName = tostring(ren_input.text):match("^%s*(.-)%s*$")
    if newBaseName == "" then
      renDlg.dismiss()
      return
    end
    renDlg.dismiss()
    local finalName = newBaseName
    if not isDir and ext ~= "" then
      finalName = newBaseName .. "." .. ext
    end
    if isDir then
      finalName = finalName .. "/"
    end
    local newFullName = dirPrefix .. finalName
    file_ops.renameZipEntry(archivePath, oldFullName, newFullName, isDir, callback)
  end)

  renDlg.setNeutralButton("Cancel", function()
    renDlg.dismiss()
  end)

  renDlg.show()
end

-- Safely delete selected entries from archive
function file_ops.deleteSelectedEntries(archivePath, toDeleteItems, callback)
  local ok, err = pcall(function()
    local srcFile = File(archivePath)
    local tmpFile = File(archivePath .. ".tmp")

    local zf = ZipFile(archivePath)
    local entries = zf.entries()
    local zos = ZipOutputStream(FileOutputStream(tmpFile))
    local buf = byte[8192]

    while entries.hasMoreElements() do
      local entry = entries.nextElement()
      local ename = entry.getName()
      local shouldDelete = false

      for _, delItem in ipairs(toDeleteItems) do
        if delItem.isDir then
          local folderPrefix = delItem.folderPath or (delItem.name .. "/")
          if ename:sub(1, #folderPrefix) == folderPrefix then
            shouldDelete = true
            break
          end
        else
          local filePath = delItem.fullPath or delItem.name
          if ename == filePath then
            shouldDelete = true
            break
          end
        end
      end

      if not shouldDelete then
        local newEntry = ZipEntry(ename)
        zos.putNextEntry(newEntry)
        if not entry.isDirectory() then
          local ins = zf.getInputStream(entry)
          local len = ins.read(buf)
          while len > 0 do
            zos.write(buf, 0, len)
            len = ins.read(buf)
          end
          ins.close()
        end
        zos.closeEntry()
      end
    end
    zf.close()
    zos.close()

    srcFile.delete()
    tmpFile.renameTo(srcFile)
  end)

  if ok then
    utils.showMessage("Deleted", "Selected item(s) deleted successfully.", callback)
  else
    utils.showMessage("Delete Failed", "Could not delete:\n" .. tostring(err), callback)
  end
end

-- Extract all archive entries to default Download/Archive Lens folder
function file_ops.extractAllFiles(archivePath, callback)
  local ok, err = pcall(function()
    local zf = ZipFile(archivePath)
    local entries = zf.entries()

    local destDir = File("/storage/emulated/0/Download/Archive Lens")
    if not destDir.exists() then
      destDir.mkdirs()
    end

    local buf = byte[8192]

    while entries.hasMoreElements() do
      local entry = entries.nextElement()
      local entryName = tostring(entry.getName())
      local outFile = File(destDir, entryName)

      if entry.isDirectory() then
        if not outFile.exists() then
          outFile.mkdirs()
        end
      else
        local parentFolder = outFile.getParentFile()
        if parentFolder and not parentFolder.exists() then
          parentFolder.mkdirs()
        end

        local ins = zf.getInputStream(entry)
        local out = FileOutputStream(outFile)
        local len = ins.read(buf)
        while len > 0 do
          out.write(buf, 0, len)
          len = ins.read(buf)
        end
        out.close()
        ins.close()
      end
    end

    zf.close()

    pcall(function()
      local ctx = activity or this
      MediaScannerConnection.scanFile(ctx, {tostring(destDir.getAbsolutePath())}, nil, nil)
    end)

    return tostring(destDir.getAbsolutePath())
  end)

  if ok then
    utils.showMessage(
      "Extract Success",
      "Files extracted successfully to:\n" .. tostring(err),
      callback
    )
  else
    utils.showMessage(
      "Extraction Failed",
      "Could not extract files:\n" .. tostring(err),
      callback
    )
  end
end

return file_ops
