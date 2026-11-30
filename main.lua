require "import"
import "android.widget.*"
import "android.view.*"
import "android.content.Intent"
import "java.io.File"
import "com.androlua.*"

local function disableFileUriExposure()
  pcall(function()
    local StrictModeClass = luajava.bindClass("android.os.StrictMode")
    local VmBuilderClass = luajava.bindClass("android.os.StrictMode$VmPolicy$Builder")
    local vmBuilder = VmBuilderClass()
    StrictModeClass.setVmPolicy(vmBuilder.build())
  end)
  pcall(function()
    local StrictModeClass = luajava.bindClass("android.os.StrictMode")
    local m = StrictModeClass.getMethod("disableDeathOnFileUriExposure", nil)
    m.invoke(nil, nil)
  end)
end

disableFileUriExposure()

local utils = require "utils"
local about = require "about"
local browser = require "browser"
local file_ops = require "file_ops"
local viewer = require "viewer"
local updater = require "updater"

local appTitle = "Archive Lens"
local dlg = nil

browser.init({
  onArchiveSelected = function(selectedPath)
    viewer.validateAndProcessArchive(selectedPath)
  end
})

function onActivityResult(requestCode, resultCode, data)
  if requestCode == 4411 and resultCode == -1 and data then
    local ctx = activity or this
    local uri = data.getData()
    local displayName = utils.getDisplayName(uri, ctx)

    if not utils.isSupportedArchive(displayName) then
      utils.showMessage(
        "Not Supported",
        "This file extension is not supported. Please select a valid archive file."
      )
      return
    end

    local ok, path = pcall(utils.uriToPath, uri, ctx)
    if ok and path then
      viewer.validateAndProcessArchive(path)
    else
      utils.showMessage(
        "File Manager",
        "Could not read the selected file:\n" .. tostring(path)
      )
    end
  elseif requestCode == 4412 and resultCode == -1 and data then
    local uri = data.getData()
    if uri then
      file_ops.handleFolderPickerResult(uri)
    end
  end
end

local layout = {
  LinearLayout,
  orientation = "vertical",
  padding = "20dp",

  {
    LinearLayout,
    orientation = "horizontal",
    layout_width = "match_parent",
    layout_height = "wrap_content",
    gravity = "center_vertical",
    layout_marginBottom = "12dp",
    {
      Button,
      text = "Exit",
      textSize = "12sp",
      layout_width = "wrap_content",
      layout_height = "wrap_content",
      onClick = function()
        if dlg then
          dlg.dismiss()
        end
      end
    },
    {
      TextView,
      text = "Archive Lens",
      textSize = "20sp",
      gravity = "center",
      layout_width = "0dp",
      layout_height = "wrap_content",
      layout_weight = "1",
      layout_marginLeft = "8dp",
      focusable = true
    }
  },

  {
    TextView,
    text = "Welcome to Archive Lens.\nA powerful utility tool to easily browse, search, sort, extract, and inspect the contents of compressed files and archives directly on your device.",
    textSize = "15sp",
    gravity = "center",
    layout_width = "match_parent",
    layout_height = "wrap_content",
    layout_marginBottom = "20dp",
    focusable = true
  },

  {
    Button,
    text = "Choose File",
    textSize = "16sp",
    layout_width = "match_parent",
    layout_marginBottom = "12dp",
    onClick = function()
      browser.showSourceChooser()
    end
  },

  {
    LinearLayout,
    orientation = "horizontal",
    layout_width = "match_parent",
    layout_height = "wrap_content",
    {
      Button,
      text = "How to Use",
      textSize = "14sp",
      layout_width = "0dp",
      layout_height = "wrap_content",
      layout_weight = "1",
      layout_marginRight = "6dp",
      onClick = function()
        about.showHowToUseDialog()
      end
    },
    {
      Button,
      text = "About & Support",
      textSize = "14sp",
      layout_width = "0dp",
      layout_height = "wrap_content",
      layout_weight = "1",
      onClick = function()
        about.showAboutSupportDialog()
      end
    }
  }
}

dlg = LuaDialog()
dlg.setTitle("")
dlg.setView(loadlayout(layout))
dlg.show()

pcall(function()
  updater.checkForUpdateAsync()
end)