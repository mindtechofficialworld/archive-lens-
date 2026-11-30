require "import"
import "android.widget.*"
import "android.view.*"
import "android.content.Intent"
import "java.io.File"
import "com.androlua.*"

local browser = {}
local utils = require "utils"

local browserDlg = nil
local currentPath = "/storage/emulated/0"

browser.onArchiveSelected = nil

function browser.init(callbacks)
  if callbacks then
    browser.onArchiveSelected = callbacks.onArchiveSelected
  end
end

local function openSystemFileManager()
  local Intent = luajava.bindClass("android.content.Intent")
  local intent = Intent(Intent.ACTION_GET_CONTENT)
  intent.setType("*/*")
  intent.addCategory(Intent.CATEGORY_OPENABLE)

  local ctx = activity or this
  local ok, err = pcall(function()
    ctx.startActivityForResult(intent, 4411)
  end)

  if not ok then
    utils.showMessage(
      "File Manager",
      "Could not open the file manager:\n" ..
      tostring(err) ..
      "\n\nOpening Device Folders instead."
    )
    browser.openBrowser("/storage/emulated/0")
  end
end

function browser.openBrowser(path)
  local folder = File(path)

  if not folder.exists() or not folder.isDirectory() then
    utils.showMessage("File Manager", "This folder is not available.")
    return
  end

  currentPath = tostring(folder.getAbsolutePath())

  local ok, files = pcall(function()
    return folder.listFiles()
  end)

  if not ok or files == nil then
    utils.showMessage(
      "File Manager",
      "Permission to read this folder was not granted, or the folder could not be read."
    )
    return
  end

  local dirs = {}
  local zips = {}

  for i = 0, #files - 1 do
    local f = files[i]
    local name = tostring(f.getName())

    if f.isDirectory() then
      table.insert(dirs, {
        name = name,
        path = tostring(f.getAbsolutePath())
      })
    elseif utils.isSupportedArchive(name) then
      table.insert(zips, {
        name = name,
        path = tostring(f.getAbsolutePath())
      })
    end
  end

  table.sort(dirs, function(a, b)
    return a.name:lower() < b.name:lower()
  end)

  table.sort(zips, function(a, b)
    return a.name:lower() < b.name:lower()
  end)

  local items = {}
  local actions = {}

  for _, item in ipairs(dirs) do
    table.insert(items, "Folder: " .. item.name)
    table.insert(actions, {
      type = "folder",
      path = item.path
    })
  end

  for _, item in ipairs(zips) do
    table.insert(items, "Archive: " .. item.name)
    table.insert(actions, {
      type = "zip",
      path = item.path
    })
  end

  if browserDlg then
    pcall(function()
      browserDlg.dismiss()
    end)
  end

  browserDlg = LuaDialog()
  browserDlg.setTitle("")

  local folderName = folder.getName()
  if folderName == "" or folderName == "0" or currentPath == "/storage/emulated/0" then
    folderName = "Internal Storage"
  end

  local isEmpty = (#items == 0)

  local brLayout = {
    LinearLayout,
    orientation = "vertical",
    padding = "12dp",
    layout_width = "match_parent",
    layout_height = "wrap_content",
    {
      LinearLayout,
      orientation = "horizontal",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      gravity = "center_vertical",
      layout_marginBottom = "10dp",
      {
        Button,
        id = "br_btn_back",
        text = "Go Back",
        textSize = "12sp",
        layout_width = "wrap_content",
        layout_height = "wrap_content"
      },
      {
        TextView,
        text = folderName,
        textSize = "16sp",
        singleLine = true,
        ellipsize = "marquee",
        layout_width = "0dp",
        layout_height = "wrap_content",
        layout_weight = "1",
        layout_marginLeft = "10dp",
        focusable = true
      }
    },
    {
      TextView,
      id = "br_empty_txt",
      text = "No folders or supported archives found in this folder.",
      textSize = "14sp",
      gravity = "center",
      padding = "20dp",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      focusable = true
    },
    {
      ListView,
      id = "br_list",
      layout_width = "match_parent",
      layout_height = "340dp"
    }
  }

  local views = {}
  browserDlg.setView(loadlayout(brLayout, views))

  local bBack = views.br_btn_back or br_btn_back
  local tEmpty = views.br_empty_txt or br_empty_txt
  local lView = views.br_list or br_list

  if isEmpty then
    tEmpty.setVisibility(0)
    lView.setVisibility(8)
  else
    tEmpty.setVisibility(8)
    lView.setVisibility(0)
    local adapter = ArrayAdapter(activity, android.R.layout.simple_list_item_1, items)
    lView.setAdapter(adapter)
  end

  bBack.onClick = function()
    browserDlg.dismiss()
    local parentFile = folder.getParentFile()

    if currentPath ~= "/storage/emulated/0" and parentFile and parentFile.exists() then
      browser.openBrowser(tostring(parentFile.getAbsolutePath()))
    else
      browser.showSourceChooser()
    end
  end

  lView.onItemClick = function(l, v, p, i)
    local selected = actions[p + 1]
    if not selected then return end

    if selected.type == "folder" then
      browser.openBrowser(selected.path)
    elseif selected.type == "zip" then
      browserDlg.dismiss()
      if browser.onArchiveSelected then
        browser.onArchiveSelected(selected.path)
      end
    end
  end

  browserDlg.show()
end

function browser.showSourceChooser()
  local chooser = LuaDialog()
  chooser.setTitle("")

  local chLayout = {
    LinearLayout,
    orientation = "vertical",
    padding = "16dp",
    layout_width = "match_parent",
    layout_height = "wrap_content",
    {
      LinearLayout,
      orientation = "horizontal",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      gravity = "center_vertical",
      layout_marginBottom = "14dp",
      {
        Button,
        id = "ch_btn_back",
        text = "Go Back",
        textSize = "12sp",
        layout_width = "wrap_content",
        layout_height = "wrap_content"
      },
      {
        TextView,
        text = "Choose Archive",
        textSize = "17sp",
        layout_width = "0dp",
        layout_height = "wrap_content",
        layout_weight = "1",
        layout_marginLeft = "10dp",
        focusable = true
      }
    },
    {
      Button,
      id = "ch_btn_internal",
      text = "Device Folders (Internal Storage)",
      textSize = "15sp",
      layout_width = "match_parent",
      layout_marginBottom = "10dp"
    },
    {
      Button,
      id = "ch_btn_fm",
      text = "File Manager",
      textSize = "15sp",
      layout_width = "match_parent"
    }
  }

  local views = {}
  chooser.setView(loadlayout(chLayout, views))

  local bBack = views.ch_btn_back or ch_btn_back
  local bInt = views.ch_btn_internal or ch_btn_internal
  local bFm = views.ch_btn_fm or ch_btn_fm

  bBack.onClick = function()
    chooser.dismiss()
  end

  bInt.onClick = function()
    chooser.dismiss()
    browser.openBrowser("/storage/emulated/0")
  end

  bFm.onClick = function()
    chooser.dismiss()
    openSystemFileManager()
  end

  chooser.show()
end

return browser