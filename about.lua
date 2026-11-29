require "import"
import "android.widget.*"
import "android.view.*"
import "android.content.Intent"
import "android.net.Uri"
import "com.androlua.*"

local about = {}

local developer = "Raiyan Raj"
local channelName = "Mind tech official world"
local tutorialUrl = "https://www.youtube.com/@Mindtechofficialworld"

-- Forward declaration of updater to fetch version and check update
local function getUpdater()
  local ok, u = pcall(require, "updater")
  if ok and u then return u end
  return nil
end

-- Helper function to launch external URL
local function openUrl(url)
  pcall(function()
    local ctx = activity or this
    local intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    ctx.startActivity(intent)
  end)
end

-- Feedback Dialog (WhatsApp & Telegram)
function about.showFeedbackDialog()
  local fbDlg = LuaDialog()
  fbDlg.setTitle("")

  local fbLayout = {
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
        id = "fb_btn_back",
        text = "Go Back",
        textSize = "12sp",
        layout_width = "wrap_content",
        layout_height = "wrap_content"
      },
      {
        TextView,
        text = "Send Feedback",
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
      id = "fb_btn_wa",
      text = "Send Feedback via WhatsApp",
      textSize = "14sp",
      layout_width = "match_parent",
      layout_marginBottom = "10dp"
    },
    {
      Button,
      id = "fb_btn_tg",
      text = "Send Feedback via Telegram",
      textSize = "14sp",
      layout_width = "match_parent"
    }
  }

  local views = {}
  fbDlg.setView(loadlayout(fbLayout, views))

  local bBack = views.fb_btn_back or fb_btn_back
  local bWa = views.fb_btn_wa or fb_btn_wa
  local bTg = views.fb_btn_tg or fb_btn_tg

  bBack.onClick = function()
    fbDlg.dismiss()
    about.showAboutSupportDialog()
  end

  bWa.onClick = function()
    fbDlg.dismiss()
    local waUrl = "https://wa.me/9779816622126?text=" .. Uri.encode("Hello Raiyan Raj, I have feedback regarding Archive Lens: ")
    openUrl(waUrl)
    about.showAboutSupportDialog()
  end

  bTg.onClick = function()
    fbDlg.dismiss()
    openUrl("https://t.me/Raiyanraj1")
    about.showAboutSupportDialog()
  end

  fbDlg.show()
end

-- Social Media Dialog
function about.showSocialMediaDialog()
  local socDlg = LuaDialog()
  socDlg.setTitle("")

  local socLayout = {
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
        id = "soc_btn_back",
        text = "Go Back",
        textSize = "12sp",
        layout_width = "wrap_content",
        layout_height = "wrap_content"
      },
      {
        TextView,
        text = "Join Us & Social Media",
        textSize = "17sp",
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
      layout_height = "300dp",
      {
        LinearLayout,
        orientation = "vertical",
        layout_width = "match_parent",
        layout_height = "wrap_content",

        {
          TextView,
          text = "Connect with us across our social media platforms to explore regular tutorials, technology updates, community support, and entertainment content.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "14dp",
          focusable = true
        },

        -- Main Technology YouTube Channel
        {
          TextView,
          text = "Subscribe our main technology channel for in-depth tech videos, Android guides, and software reviews:",
          textSize = "13sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "4dp",
          focusable = true
        },
        {
          Button,
          text = "Subscribe YouTube Channel",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "12dp",
          onClick = function()
            openUrl("https://www.youtube.com/@Mindtechofficialworld")
          end
        },

        -- Second YouTube Channel
        {
          TextView,
          text = "Subscribe our second channel for short comedy, poetry, music, and trending videos:",
          textSize = "13sp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          layout_marginBottom = "4dp",
          focusable = true
        },
        {
          Button,
          text = "Subscribe My Second YouTube Channel",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "12dp",
          onClick = function()
            openUrl("https://www.youtube.com/@Raiyanrajofficialworld")
          end
        },

        -- Telegram Channel
        {
          Button,
          text = "Join Telegram Channel",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "8dp",
          onClick = function()
            openUrl("https://t.me/Mindtechofficialworld")
          end
        },

        -- WhatsApp Channel
        {
          Button,
          text = "Join WhatsApp Channel",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "8dp",
          onClick = function()
            openUrl("https://whatsapp.com/channel/0029VaU02J88V0tkkfsD3n0R")
          end
        },

        -- WhatsApp Group
        {
          Button,
          text = "Join WhatsApp Group",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "8dp",
          onClick = function()
            openUrl("https://wa.me/9779816622126")
          end
        },

        -- Instagram
        {
          Button,
          text = "Follow Instagram",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "8dp",
          onClick = function()
            openUrl("https://www.instagram.com/raiyanraj999")
          end
        },

        -- TikTok
        {
          Button,
          text = "Follow TikTok",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "6dp",
          onClick = function()
            openUrl("https://www.tiktok.com/@Raiyanraj999")
          end
        }
      }
    }
  }

  local views = {}
  socDlg.setView(loadlayout(socLayout, views))

  local bBack = views.soc_btn_back or soc_btn_back
  bBack.onClick = function()
    socDlg.dismiss()
    about.showAboutSupportDialog()
  end

  socDlg.show()
end

-- How to Use Dialog
function about.showHowToUseDialog()
  local howDlg = LuaDialog()
  howDlg.setTitle("")

  local howLayout = {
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
      layout_marginBottom = "8dp",
      {
        Button,
        id = "how_btn_back",
        text = "Go Back",
        textSize = "12sp",
        layout_width = "wrap_content",
        layout_height = "wrap_content"
      },
      {
        TextView,
        text = "How to Use",
        textSize = "17sp",
        layout_width = "0dp",
        layout_height = "wrap_content",
        layout_weight = "1",
        layout_marginLeft = "10dp",
        focusable = true
      },
      {
        Button,
        id = "how_btn_video",
        text = "Watch Video Tutorial",
        textSize = "11sp",
        layout_width = "wrap_content",
        layout_height = "wrap_content"
      }
    },
    {
      TextView,
      text = "• Created By: " .. developer .. " | " .. channelName,
      textSize = "14sp",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      layout_marginBottom = "10dp",
      focusable = true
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
          text = "1. Selecting an Archive:\nTap 'Choose File' on the main screen to pick any compressed file (.zip, .apk, .7z, .rar, etc.) from storage.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "12dp",
          focusable = true
        },
        {
          TextView,
          text = "2. Browsing Folders:\nTap on any folder inside the list to open it. Tap 'Back' at top left to return to the parent directory.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "12dp",
          focusable = true
        },
        {
          TextView,
          text = "3. Search:\nTap 'Search' in the top bar and type in the search box to instantly find files inside the archive.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "12dp",
          focusable = true
        },
        {
          TextView,
          text = "4. Selecting Files & Folders:\nLong-press any file or folder to select it. When selected, the bottom action bar appears.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "12dp",
          focusable = true
        },
        {
          TextView,
          text = "5. Extracting Content:\n• Extract Selected Files: Instantly saves selected items to 'Download/Archive Lens'.\n• Save As: Allows choosing any custom folder via the system picker.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "12dp",
          focusable = true
        },
        {
          TextView,
          text = "6. Actions:\n• Open With: Directly launch or preview the file in compatible apps (files only).\n• Share: Send selected files or folders directly via apps.\n• Rename: Safely change name.\n• Delete: Remove unwanted items directly from the archive.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "12dp",
          focusable = true
        },
        {
          TextView,
          text = "7. Archive Details:\nTap 'More Option' in the top bar to inspect File Info with compression ratios and entries count.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "6dp",
          focusable = true
        }
      }
    }
  }

  local views = {}
  howDlg.setView(loadlayout(howLayout, views))

  local bBack = views.how_btn_back or how_btn_back
  local bVideo = views.how_btn_video or how_btn_video

  bBack.onClick = function()
    howDlg.dismiss()
  end

  bVideo.onClick = function()
    openUrl(tutorialUrl)
  end

  howDlg.show()
end

-- About & Support Dialog
function about.showAboutSupportDialog()
  local u = getUpdater()
  local currentVerName = u and u.CURRENT_VERSION_NAME or "1.0"

  local aboutDlg = LuaDialog()
  aboutDlg.setTitle("")

  local aboutLayout = {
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
      layout_marginBottom = "6dp",
      {
        Button,
        id = "btn_ab_back",
        text = "Go Back",
        textSize = "12sp",
        layout_width = "wrap_content",
        layout_height = "wrap_content"
      },
      {
        TextView,
        text = "About & Support",
        textSize = "17sp",
        layout_width = "0dp",
        layout_height = "wrap_content",
        layout_weight = "1",
        layout_marginLeft = "10dp",
        focusable = true
      }
    },
    {
      TextView,
      text = "Current Version: " .. currentVerName,
      textSize = "14sp",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      layout_marginBottom = "10dp",
      focusable = true
    },
    {
      ScrollView,
      layout_width = "match_parent",
      layout_height = "230dp",
      layout_marginBottom = "12dp",
      {
        LinearLayout,
        orientation = "vertical",
        layout_width = "match_parent",
        layout_height = "wrap_content",
        {
          TextView,
          text = "• Overview:\nArchive Lens is a lightweight utility designed for inspecting compressed containers efficiently without full extraction.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Supported Formats:\nZIP, JAR, APK, 7Z, TAR, GZIP, BZIP2, XZ, AR, ARJ, CPIO, Unix Dump, RAR, RAR5, CAB, ISO, and Zstandard.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Supported Protection:\nHandles standard AES-128, AES-256, and ZipCrypto encryption mechanisms.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Capacity Limit:\nFully supports archive containers up to 2 GB in size.",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Creator Details:\nDeveloped by " .. developer .. ", a passionate blind programmer and digital accessibility content creator, dedicated to building assistive and accessible tools for the blind community on YouTube channel " .. channelName .. ".",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "10dp",
          focusable = true
        },
        {
          TextView,
          text = "• Created By:\n" .. developer .. " (" .. channelName .. ")",
          textSize = "14sp",
          layout_width = "match_parent",
          layout_marginBottom = "6dp",
          focusable = true
        }
      }
    },
    {
      LinearLayout,
      orientation = "horizontal",
      layout_width = "match_parent",
      layout_height = "wrap_content",
      {
        Button,
        id = "btn_ab_social",
        text = "Join Us",
        textSize = "11sp",
        layout_width = "0dp",
        layout_height = "wrap_content",
        layout_weight = "1",
        layout_marginRight = "4dp"
      },
      {
        Button,
        id = "btn_ab_fb",
        text = "Feedback",
        textSize = "11sp",
        layout_width = "0dp",
        layout_height = "wrap_content",
        layout_weight = "1",
        layout_marginRight = "4dp"
      },
      {
        Button,
        id = "btn_ab_update",
        text = "Check Update",
        textSize = "11sp",
        layout_width = "0dp",
        layout_height = "wrap_content",
        layout_weight = "1.2"
      }
    }
  }

  local views = {}
  aboutDlg.setView(loadlayout(aboutLayout, views))

  local bSoc = views.btn_ab_social or btn_ab_social
  local bFb = views.btn_ab_fb or btn_ab_fb
  local bUpdate = views.btn_ab_update or btn_ab_update
  local bBack = views.btn_ab_back or btn_ab_back

  bSoc.onClick = function()
    aboutDlg.dismiss()
    about.showSocialMediaDialog()
  end

  bFb.onClick = function()
    aboutDlg.dismiss()
    about.showFeedbackDialog()
  end

  bUpdate.onClick = function()
    aboutDlg.dismiss()
    local upd = getUpdater()
    if not upd then
      about.showAboutSupportDialog()
      return
    end

    upd.manualCheckForUpdate(function(status, info)
      if status == "no_internet" then
        local d = LuaDialog()
        d.setTitle("Internet Error")
        d.setMessage("No active internet connection found.\nPlease check your connection and try again.")
        d.setButton("OK", function()
          d.dismiss()
          about.showAboutSupportDialog()
        end)
        d.show()

      elseif status == "up_to_date" then
        local d = LuaDialog()
        d.setTitle("No Update Available")
        d.setMessage("You are already using the latest version.\n\nCurrent Version: " .. tostring(upd.CURRENT_VERSION_NAME))
        d.setButton("OK", function()
          d.dismiss()
          about.showAboutSupportDialog()
        end)
        d.show()

      elseif status == "update_available" and info then
        local d = LuaDialog()
        d.setTitle("Update Available Now")

        local upLayout = {
          LinearLayout,
          orientation = "vertical",
          padding = "16dp",
          layout_width = "match_parent",
          layout_height = "wrap_content",
          {
            TextView,
            text = "A new update is available!\n\n• Current Version: " .. tostring(upd.CURRENT_VERSION_NAME) .. "\n• Server Version: " .. tostring(info.version_name) .. "\n\nChangelog:\n" .. tostring(info.changelog),
            textSize = "14sp",
            layout_width = "match_parent",
            layout_height = "wrap_content",
            layout_marginBottom = "14dp",
            focusable = true
          }
        }

        d.setView(loadlayout(upLayout))
        d.setButton("Update Now", function()
          d.dismiss()
          local filesToDownload = info.files
          if not filesToDownload or #filesToDownload == 0 then
            filesToDownload = { "main.lua", "utils.lua", "about.lua", "browser.lua", "file_ops.lua", "viewer.lua", "updater.lua" }
          end
          upd.performUpdate(filesToDownload, info.version_name)
        end)

        d.setNeutralButton("Later", function()
          d.dismiss()
          about.showAboutSupportDialog()
        end)

        d.show()

      elseif status == "error" then
        local d = LuaDialog()
        d.setTitle("Check Failed")
        d.setMessage("Could not retrieve update information from server. Please try again later.")
        d.setButton("OK", function()
          d.dismiss()
          about.showAboutSupportDialog()
        end)
        d.show()
      end
    end)
  end

  bBack.onClick = function()
    aboutDlg.dismiss()
  end

  aboutDlg.show()
end

return about
