-- SPDX-License-Identifier: GPL-2.0-or-later
-- Copyright (C) 2026 Brian Lovett
--[[
    import_pixel_result.lua - import the latest local Pixel Studio still

    Enable in script_manager and assign "import latest Pixel Studio image"
    in shortcuts. Pixel Studio writes a JPEG, PNG or WebP and a text file
    containing only its basename in ~/PixelStudio. Other producers can use
    the same handoff. Files must stay in place after import.

    Only an explicit shortcut registers a file in the library. No shell, URL
    handling, API key, upload, background watcher or document export.
    Use the PixelStudio film roll if the current collection hides the result.
]]

local dt = require "darktable"
local du = require "lib/dtutils"
local MODULE = "import_pixel_result"
du.check_min_api_version("7.0.0", MODULE)

local _ = dt.gettext.gettext
local script_data = {
  metadata = {
    name = _("import latest Pixel Studio image"),
    purpose = _("add a local PixelDojo or PixelRouter result to the library"),
    author = "Brian Lovett",
    help = "https://github.com/blovett80/pixel-creative-plugins/tree/main/raster#darktable"
  }
}

local function import_latest()
  local home = os.getenv(dt.configuration.running_os == "windows" and "USERPROFILE" or "HOME")
  if not home or home == "" then
    dt.print(_("cannot locate the home directory"))
    return
  end
  local folder = home .. "/PixelStudio/"
  local marker = io.open(folder .. "latest-image.txt", "rb")
  if not marker then
    dt.print(_("save a Pixel Studio image first"))
    return
  end
  local name = marker:read(256) or ""
  marker:close()
  name = name:gsub("[\r\n]+$", "")
  local allowed = {jpg = true, jpeg = true, png = true, webp = true}
  local extension = name:match("^[%w_-]+%.(%w+)$")
  if #name > 240 or not extension or not allowed[extension:lower()] then
    dt.print(_("invalid Pixel Studio image filename"))
    return
  end
  local path = folder .. name
  local file = io.open(path, "rb")
  if not file then
    dt.print(_("the latest Pixel Studio image is missing"))
    return
  end
  file:close()
  local ok, image = pcall(dt.database.import, path)
  if not ok or not image then
    dt.print(_("could not import the Pixel Studio image"))
    return
  end
  dt.print(_("Pixel Studio image in library") .. ": " .. name)
end

dt.register_event(MODULE, "shortcut", import_latest, _("import latest Pixel Studio image"))

function script_data.destroy()
  dt.destroy_event(MODULE, "shortcut")
end

return script_data
