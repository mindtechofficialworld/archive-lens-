require "import"
import "android.widget.*"
import "android.view.*"
import "java.io.File"
import "java.util.zip.ZipFile"
import "com.androlua.*"

local viewer = {}
local utils = require "utils"
local file_ops = require "file_ops"

-- Maximum file size limit: 2 GB
local MAX_FILE_SIZE = 2 * 1024 * 1024 * 1024

local currentArchivePath = nil

-- File Info Dialog (Top Close Button + Heading + Scrollable Info)
local function showArchiveInfo(path, callback)
  local f = File(path)
  local ext = path:match("^.+(%..+)$") or ".zip"
  local fileCount = 0
  local folderCount = 0
  local totalUncompressed = 0

  pcall(function()
    local zf = ZipFile(path)
    local entries = zf.entries()
    while entries.hasMoreElements() do
      local entry = entries.nextElement()
      if entry.isDirectory() then
        folderCount = folderCount + 1
      else
        fileCount = fileCount + 1
        totalUncompressed = totalUncompressed + entry.getSize()
      end
    end
    zf.close()
  end)

  local infoDlg = LuaDialog()
  infoDlg.setTitle("")

  local infoLayout = {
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
      layout_marginBottom = "10dp",
      {
        Button,
        id = "info_btn_close",
        text = "Close",
        textSize = "12sp",
        layout_width = "wrap_content",
        layout_height = "wrap_content"
      },
      {
        TextView,
        text = "File Info",
        textSize = "18sp",
        layout_width = "0dp",
        layout_height = "wrap_content",
        layout_weight = "1",
        layout_marginLeft = "10dp",
        focusable = true
      }
    },
    {
      ScrollView,
      layout_width = "match_parent",
      layout_height = "260dp",
      {
        LinearLayout,
        orientation = "vertical",
        layout_width = "match_parent",
        layout_height = "wrap_content",
        {
          TextView,
          text = "• File Format:\n" .. ext:upper():gsub("%.", ""),
          textSize = "14sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Archive Size:\n" .. utils.formatSize(f.length()),
          textSize = "14sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Total Entries:\n" .. (fileCount + folderCount) .. " entries (" .. fileCount .. " files, " .. folderCount .. " folders)",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Total Uncompressed Size:\n" .. utils.formatSize(totalUncompressed),
          textSize = "14sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Total Compressed Size:\n" .. utils.formatSize(f.length()),
          textSize = "14sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Encryption:\nStandard / None detected",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Editing Support:\nTransactional updates supported",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "6dp",
          focusable = true
        }
      }
    }
  }

  local views = {}
  infoDlg.setView(loadlayout(infoLayout, views))

  local bClose = views.info_btn_close or info_btn_close
  bClose.onClick = function()
    infoDlg.dismiss()
    if callback then callback() end
  end

  infoDlg.show()
end

-- Display archive contents with Folder Browsing
function viewer.showArchiveContents(path)
  currentArchivePath = path

  local ok, result = pcall(function()
    local zf = ZipFile(path)
    local entries = zf.entries()
    local rawEntries = {}

    while entries.hasMoreElements() do
      local entry = entries.nextElement()
      local name = tostring(entry.getName())
      local size = entry.getSize()

      table.insert(rawEntries, {
        name = name,
        isDir = entry.isDirectory(),
        size = size
      })
    end

    zf.close()

    local currentFolderPrefix = ""
    local entriesList = {}
    local currentList = {}
    local contentDialog = nil
    local searchVisible = false
    local currentFolderCount = 0
    local currentFileCount = 0

    -- Function to get entries belonging to a folder level and count items
    local function loadFolderLevel(folderPrefix)
      currentFolderPrefix = folderPrefix or ""
      entriesList = {}
      local folderMap = {}
      local fileList = {}

      for _, entry in ipairs(rawEntries) do
        local name = entry.name
        if currentFolderPrefix == "" or name:sub(1, #currentFolderPrefix) == currentFolderPrefix then
          local sub = name:sub(#currentFolderPrefix + 1)
          if sub:sub(1, 1) == "/" then sub = sub:sub(2) end

          local slashPos = sub:find("/")
          if slashPos then
            local dirName = sub:sub(1, slashPos - 1)
            if not folderMap[dirName] then
              folderMap[dirName] = true
              table.insert(entriesList, {
                name = dirName,
                isDir = true,
                folderPath = (currentFolderPrefix == "" and dirName or (currentFolderPrefix .. dirName)) .. "/",
                size = 0,
                selected = false
              })
            end
          else
            if sub ~= "" then
              table.insert(fileList, {
                name = sub,
                fullPath = name,
                isDir = false,
                size = entry.size,
                selected = false
              })
            end
          end
        end
      end

      table.sort(entriesList, function(a, b) return a.name:lower() < b.name:lower() end)
      table.sort(fileList, function(a, b) return a.name:lower() < b.name:lower() end)

      currentFolderCount = #entriesList
      currentFileCount = #fileList

      for _, f in ipairs(fileList) do
        table.insert(entriesList, f)
      end

      currentList = entriesList
    end

    loadFolderLevel("")

    local function getDisplayItems(list)
      local disp = {}

      for _, item in ipairs(list) do
        local prefix = ""

        if item.selected then
          prefix = "[Selected] "
        end

        if item.isDir then
          table.insert(
            disp,
            prefix .. "Folder: " .. item.name
          )
        else
          table.insert(
            disp,
            prefix .. item.name .. " | " ..
            utils.formatSize(item.size)
          )
        end
      end

      return disp
    end

    local function getSelectedCount()
      local count = 0
      for _, item in ipairs(entriesList) do
        if item.selected then
          count = count + 1
        end
      end
      return count
    end

    local function getSelectedItems()
      local list = {}
      for _, item in ipairs(entriesList) do
        if item.selected then
          table.insert(list, item)
        end
      end
      return list
    end

    local function areAllSelected()
      local totalValid = 0
      for _, item in ipairs(entriesList) do
        totalValid = totalValid + 1
        if not item.selected then
          return false
        end
      end
      return totalValid > 0
    end

    local function deselectAll()
      for _, item in ipairs(entriesList) do
        item.selected = false
      end
      for _, item in ipairs(currentList) do
        item.selected = false
      end
    end

    local function selectAll()
      for _, item in ipairs(entriesList) do
        item.selected = true
      end
    end

    local function openContentsDialog()
      if contentDialog then
        pcall(function() contentDialog.dismiss() end)
        contentDialog = nil
      end

      contentDialog = LuaDialog()
      contentDialog.setTitle("")
      local archiveName = File(path).getName()

      local headerTitle = ""
      if currentFolderPrefix == "" then
        headerTitle = archiveName .. " (" .. currentFolderCount .. " Folders, " .. currentFileCount .. " Files)"
      else
        local trimmed = currentFolderPrefix:gsub("/$", "")
        local folderOnlyName = trimmed:match("([^/]+)$") or trimmed
        headerTitle = folderOnlyName .. " (" .. currentFolderCount .. " Folders, " .. currentFileCount .. " Files)"
      end

      local contentLayout = {
        LinearLayout,
        orientation = "vertical",
        padding = "12dp",
        layout_width = "match_parent",
        layout_height = "match_parent",
        {
          LinearLayout,
          orientation = "horizontal",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          gravity = "center_vertical",
          layout_marginBottom = "8dp",
          {
            Button,
            id = "btn_back",
            text = "Back",
            textSize = "10sp",
            minWidth = "0dp",
            minHeight = "0dp",
            paddingLeft = "6dp",
            paddingRight = "6dp",
            paddingTop = "4dp",
            paddingBottom = "4dp",
            layout_width = "wrap_content",
            layout_height = "wrap_content"
          },
          {
            TextView,
            id = "txt_title",
            text = headerTitle,
            textSize = "12sp",
            textColor = "0xFFFFFFFF",
            singleLine = true,
            ellipsize = "marquee",
            layout_width = "0dp",
            layout_height = "wrap_content",
            layout_weight = "1",
            layout_marginLeft = "4dp",
            layout_marginRight = "4dp",
            focusable = true
          },
          {
            Button,
            id = "btn_toggle_search",
            text = "Search",
            textSize = "10sp",
            minWidth = "0dp",
            minHeight = "0dp",
            paddingLeft = "6dp",
            paddingRight = "6dp",
            paddingTop = "4dp",
            paddingBottom = "4dp",
            layout_width = "wrap_content",
            layout_height = "wrap_content",
            layout_marginRight = "3dp"
          },
          {
            Button,
            id = "btn_more",
            text = "More Option",
            textSize = "10sp",
            minWidth = "0dp",
            minHeight = "0dp",
            paddingLeft = "6dp",
            paddingRight = "6dp",
            paddingTop = "4dp",
            paddingBottom = "4dp",
            layout_width = "wrap_content",
            layout_height = "wrap_content"
          }
        },
        {
          EditText,
          id = "search_box",
          hint = "Search files...",
          singleLine = true,
          textSize = "13sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "6dp"
        },
        {
          TextView,
          id = "empty_view_txt",
          text = "Archive is empty.",
          textSize = "15sp",
          gravity = "center",
          padding = "24dp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          focusable = true
        },
        {
          ListView,
          id = "file_list",
          layout_width = "match_parent",
          layout_height = "300dp"
        },
        {
          LinearLayout,
          id = "bottom_action_bar",
          orientation = "horizontal",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginTop = "8dp",
          {
            Button,
            id = "btn_open_with",
            text = "Open With",
            textSize = "10sp",
            layout_width = "0dp",
            layout_height = "wrap_content",
            layout_weight = "1"
          },
          {
            Button,
            id = "btn_extract_sel",
            text = "Extract Selected Files",
            textSize = "10sp",
            layout_width = "0dp",
            layout_height = "wrap_content",
            layout_weight = "1.5",
            layout_marginLeft = "2dp"
          },
          {
            Button,
            id = "btn_share",
            text = "Share",
            textSize = "10sp",
            layout_width = "0dp",
            layout_height = "wrap_content",
            layout_weight = "1",
            layout_marginLeft = "2dp"
          },
          {
            Button,
            id = "btn_rename",
            text = "Rename",
            textSize = "10sp",
            layout_width = "0dp",
            layout_height = "wrap_content",
            layout_weight = "1",
            layout_marginLeft = "2dp"
          },
          {
            Button,
            id = "btn_delete",
            text = "Delete",
            textSize = "10sp",
            layout_width = "0dp",
            layout_height = "wrap_content",
            layout_weight = "1",
            layout_marginLeft = "2dp"
          },
          {
            Button,
            id = "btn_save_as",
            text = "Save As",
            textSize = "10sp",
            layout_width = "0dp",
            layout_height = "wrap_content",
            layout_weight = "1",
            layout_marginLeft = "2dp"
          }
        }
      }

      contentDialog.setView(loadlayout(contentLayout))

      search_box.setVisibility(searchVisible and 0 or 8)

      local selectedCount = getSelectedCount()
      local selectedList = getSelectedItems()
      bottom_action_bar.setVisibility(selectedCount > 0 and 0 or 8)

      local canShowOpenWith = (selectedCount == 1 and not selectedList[1].isDir)
      btn_open_with.setVisibility(canShowOpenWith and 0 or 8)

      btn_rename.setVisibility(selectedCount == 1 and 0 or 8)

      local function refreshListUI(listToRender, emptyMsg)
        if #listToRender == 0 then
          empty_view_txt.setText(emptyMsg or "Archive is empty.")
          empty_view_txt.setVisibility(0)
          file_list.setVisibility(8)
        else
          empty_view_txt.setVisibility(8)
          file_list.setVisibility(0)
          local displayNames = getDisplayItems(listToRender)
          local adapter = ArrayAdapter(activity, android.R.layout.simple_list_item_1, displayNames)
          file_list.setAdapter(adapter)
        end
      end

      refreshListUI(currentList, "Archive is empty.")

      btn_toggle_search.onClick = function()
        searchVisible = not searchVisible
        search_box.setVisibility(searchVisible and 0 or 8)
        if searchVisible then
          search_box.requestFocus()
        else
          search_box.setText("")
          currentList = entriesList
          refreshListUI(currentList, "Archive is empty.")
        end
      end

      search_box.addTextChangedListener({
        onTextChanged = function(s, start, before, count)
          local query = tostring(search_box.text):lower()
          local filtered = {}
          for _, item in ipairs(entriesList) do
            if query == "" or item.name:lower():find(query, 1, true) then
              table.insert(filtered, item)
            end
          end
          currentList = filtered
          refreshListUI(currentList, query == "" and "Archive is empty." or "No result found.")
        end
      })

      file_list.onItemClick = function(l, v, p, id)
        local selectedItem = currentList[p + 1]
        if not selectedItem then
          return
        end

        if selectedItem.isDir then
          searchVisible = false
          loadFolderLevel(selectedItem.folderPath)
          openContentsDialog()
          return
        end

        if getSelectedCount() > 0 then
          selectedItem.selected = not selectedItem.selected
          openContentsDialog()
        else
          local entryPath = selectedItem.fullPath or selectedItem.name
          file_ops.openSingleFile(path, entryPath)
        end
      end

      file_list.onItemLongClick = function(l, v, p, id)
        local selectedItem = currentList[p + 1]
        if not selectedItem then
          return false
        end

        selectedItem.selected = not selectedItem.selected
        openContentsDialog()
        return true
      end

      btn_open_with.onClick = function()
        local sel = getSelectedItems()
        if #sel == 1 and not sel[1].isDir then
          local entryPath = sel[1].fullPath or sel[1].name
          file_ops.openSingleFile(path, entryPath)
        end
      end

      btn_extract_sel.onClick = function()
        file_ops.extractSelectedFilesTo(path, currentList, "/storage/emulated/0/Download/Archive Lens", function()
          deselectAll()
          openContentsDialog()
        end)
      end

      btn_share.onClick = function()
        file_ops.shareSelectedFiles(path, currentList)
        deselectAll()
        openContentsDialog()
      end

      btn_delete.onClick = function()
        local confirmDlg = LuaDialog()
        confirmDlg.setTitle("Confirm Delete")
        confirmDlg.setMessage("Are you sure you want to delete the selected item(s)? This action cannot be undone.")
        confirmDlg.setButton("Delete", function()
          confirmDlg.dismiss()
          local toDelete = {}
          for _, item in ipairs(currentList) do
            if item.selected then
              table.insert(toDelete, item)
            end
          end
          if #toDelete == 0 then
            utils.showMessage("Delete", "No item selected to delete.")
            return
          end
          file_ops.deleteSelectedEntries(path, toDelete, function()
            deselectAll()
            if contentDialog then
              contentDialog.dismiss()
              contentDialog = nil
            end
            viewer.showArchiveContents(path)
          end)
        end)
        confirmDlg.setNeutralButton("Cancel", function()
          confirmDlg.dismiss()
        end)
        confirmDlg.show()
      end

      btn_rename.onClick = function()
        local sel = getSelectedItems()
        if #sel == 1 then
          local targetItem = sel[1]
          local targetPath = targetItem.isDir and (targetItem.folderPath or (targetItem.name .. "/")) or (targetItem.fullPath or targetItem.name)
          file_ops.showRenameDialog(path, targetPath, targetItem.isDir, function()
            deselectAll()
            if contentDialog then
              contentDialog.dismiss()
              contentDialog = nil
            end
            viewer.showArchiveContents(path)
          end)
        end
      end

      btn_save_as.onClick = function()
        file_ops.startSaveAs(path, currentList, function()
          deselectAll()
          openContentsDialog()
        end)
      end

      btn_back.onClick = function()
        if getSelectedCount() > 0 then
          deselectAll()
          openContentsDialog()
        elseif currentFolderPrefix ~= "" then
          searchVisible = false
          local parentPrefix = currentFolderPrefix:gsub("/$", ""):match("^(.*)/[^/]+$")
          if parentPrefix and parentPrefix ~= "" then
            parentPrefix = parentPrefix .. "/"
          else
            parentPrefix = ""
          end
          loadFolderLevel(parentPrefix)
          openContentsDialog()
        else
          if contentDialog then
            contentDialog.dismiss()
            contentDialog = nil
          end
        end
      end

      -- More Option Dialog (Top Close Button + Options)
      btn_more.onClick = function()
        local allSelectedNow = areAllSelected()
        local selectOptionText = allSelectedNow and "Deselect All" or "Select All"

        local moreDlg = LuaDialog()
        moreDlg.setTitle("")

        local moreLayout = {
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
            layout_marginBottom = "12dp",
            {
              Button,
              id = "more_btn_close",
              text = "Close",
              textSize = "12sp",
              layout_width = "wrap_content",
              layout_height = "wrap_content"
            },
            {
              TextView,
              text = "More Option",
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
            id = "more_btn_sort",
            text = "Sort By",
            textSize = "14sp",
            layout_width = "match_parent",
            layout_marginBottom = "8dp"
          },
          {
            Button,
            id = "more_btn_select",
            text = selectOptionText,
            textSize = "14sp",
            layout_width = "match_parent",
            layout_marginBottom = "8dp"
          },
          {
            Button,
            id = "more_btn_extract",
            text = "Extract All",
            textSize = "14sp",
            layout_width = "match_parent",
            layout_marginBottom = "8dp"
          },
          {
            Button,
            id = "more_btn_info",
            text = "File Info",
            textSize = "14sp",
            layout_width = "match_parent"
          }
        }

        local mViews = {}
        moreDlg.setView(loadlayout(moreLayout, mViews))

        local mClose = mViews.more_btn_close or more_btn_close
        local mSort = mViews.more_btn_sort or more_btn_sort
        local mSelect = mViews.more_btn_select or more_btn_select
        local mExtract = mViews.more_btn_extract or more_btn_extract
        local mInfo = mViews.more_btn_info or more_btn_info

        mClose.onClick = function()
          moreDlg.dismiss()
          openContentsDialog()
        end

        mSort.onClick = function()
          moreDlg.dismiss()
          local sortDlg = LuaDialog()
          sortDlg.setTitle("")

          local sortLayout = {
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
              layout_marginBottom = "12dp",
              {
                Button,
                id = "sort_btn_close",
                text = "Close",
                textSize = "12sp",
                layout_width = "wrap_content",
                layout_height = "wrap_content"
              },
              {
                TextView,
                text = "Sort By",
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
              id = "sort_az",
              text = "Name: A to Z",
              textSize = "14sp",
              layout_width = "match_parent",
              layout_marginBottom = "8dp"
            },
            {
              Button,
              id = "sort_za",
              text = "Name: Z to A",
              textSize = "14sp",
              layout_width = "match_parent",
              layout_marginBottom = "8dp"
            },
            {
              Button,
              id = "sort_sl",
              text = "Size: Small to Large",
              textSize = "14sp",
              layout_width = "match_parent",
              layout_marginBottom = "8dp"
            },
            {
              Button,
              id = "sort_ls",
              text = "Size: Large to Small",
              textSize = "14sp",
              layout_width = "match_parent"
            }
          }

          local sViews = {}
          sortDlg.setView(loadlayout(sortLayout, sViews))

          local sClose = sViews.sort_btn_close or sort_btn_close
          local sAz = sViews.sort_az or sort_az
          local sZa = sViews.sort_za or sort_za
          local sSl = sViews.sort_sl or sort_sl
          local sLs = sViews.sort_ls or sort_ls

          sClose.onClick = function()
            sortDlg.dismiss()
            openContentsDialog()
          end

          sAz.onClick = function()
            sortDlg.dismiss()
            table.sort(currentList, function(a, b)
              return string.lower(a.name) < string.lower(b.name)
            end)
            openContentsDialog()
          end

          sZa.onClick = function()
            sortDlg.dismiss()
            table.sort(currentList, function(a, b)
              return string.lower(a.name) > string.lower(b.name)
            end)
            openContentsDialog()
          end

          sSl.onClick = function()
            sortDlg.dismiss()
            table.sort(currentList, function(a, b)
              return a.size < b.size
            end)
            openContentsDialog()
          end

          sLs.onClick = function()
            sortDlg.dismiss()
            table.sort(currentList, function(a, b)
              return a.size > b.size
            end)
            openContentsDialog()
          end

          sortDlg.show()
        end

        mSelect.onClick = function()
          moreDlg.dismiss()
          if allSelectedNow then
            deselectAll()
          else
            selectAll()
          end
          openContentsDialog()
        end

        mExtract.onClick = function()
          moreDlg.dismiss()
          file_ops.extractAllFiles(path, function()
            deselectAll()
            openContentsDialog()
          end)
        end

        mInfo.onClick = function()
          moreDlg.dismiss()
          showArchiveInfo(path, function()
            openContentsDialog()
          end)
        end

        moreDlg.show()
      end

      contentDialog.show()
    end

    openContentsDialog()
    return true
  end)

  if not ok then
    utils.showMessage(
      "Archive Error",
      "The archive file could not be read or may have unsupported encryption:\n"
        .. tostring(result)
    )
  end
end

-- Validate and process archive
function viewer.validateAndProcessArchive(path)
  if not path then return end

  if not utils.isSupportedArchive(path) then
    utils.showMessage(
      "Not Supported",
      "This file extension is not supported. Please select a valid archive file."
    )
    return
  end

  local f = File(path)

  if not f.exists() then
    utils.showMessage("Error", "File does not exist.")
    return
  end

  local fileSize = f.length()

  if fileSize > MAX_FILE_SIZE then
    utils.showMessage(
      "File Too Large",
      "File size exceeds the 2 GB limit. Please select a smaller file."
    )
    return
  end

  viewer.showArchiveContents(path)
end

return viewer