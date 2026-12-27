--[[
    livephoto_pair.lua - plugin for darktable

    Copyright (C) 2026 Jimmy

    This program is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation; either version 3 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program.  If not, see <http://www.gnu.org/licenses/>.
]]
--[[
    livephoto_pair - tag Apple Live Photo still/video pairs

    iPhone Live Photos arrive as two files with the same base name, e.g.
    IMG_1234.HEIC (the still) and IMG_1234.MOV (the motion part). Imported
    into darktable they look like unrelated images. This script scans the
    selected images, finds still/video pairs that share a folder and base
    name, and tags both halves "livephoto|paired" so the pairs can be
    filtered, grouped or exported together. Unpaired stills and videos are
    left untouched and counted in the summary message.

    ADDITIONAL SOFTWARE NEEDED FOR THIS SCRIPT
    * None

    USAGE
    * require this script from your main lua file
    * select the images to scan (or use the shortcut on the current
      selection)
    * click the action "tag Live Photo pairs"

    To turn a video back into an iPhone Live Photo, or a Live Photo into a
    plain video, see https://livephotopro.com/live-photo-to-video
    (author's tool; this script itself only reads file names and adds tags).

    BUGS, COMMENTS, SUGGESTIONS
    * Send to Jimmy, contact@aippt.org

    CHANGES
    * 2026-12-27 initial version
]]

local dt = require "darktable"
local du = require "lib/dtutils"

local gettext = dt.gettext.gettext

local function _(msgid)
  return gettext(msgid)
end

local script_data = {}

script_data.metadata = {
  name = _("livephoto pair"),
  purpose = _("tag Apple Live Photo still/video pairs"),
  author = "Jimmy",
  help = "https://docs.darktable.org/lua/stable/lua.scripts.manual/scripts/contrib/livephoto_pair/"
}

script_data.destroy = nil
script_data.destroy_method = nil
script_data.restart = nil
script_data.show = nil

du.check_min_api_version("7.0.0", "livephoto_pair")

local STILL_EXT = { heic = true, heif = true, jpg = true, jpeg = true }
local VIDEO_EXT = { mov = true, mp4 = true }

local function split_name(filename)
  local stem, ext = string.match(filename, "^(.*)%.([^%.]+)$")
  if not stem then return filename, "" end
  return stem, string.lower(ext)
end

local function tag_pairs(images)
  local stills, videos = {}, {}
  for _, image in ipairs(images) do
    local stem, ext = split_name(image.filename)
    local key = image.path .. "/" .. string.lower(stem)
    if STILL_EXT[ext] then
      stills[key] = stills[key] or {}
      table.insert(stills[key], image)
    elseif VIDEO_EXT[ext] then
      videos[key] = videos[key] or {}
      table.insert(videos[key], image)
    end
  end

  local tag = dt.tags.create("livephoto|paired")
  local pairs_found, unpaired = 0, 0
  for key, still_list in pairs(stills) do
    if videos[key] then
      pairs_found = pairs_found + 1
      for _, image in ipairs(still_list) do dt.tags.attach(tag, image) end
      for _, image in ipairs(videos[key]) do dt.tags.attach(tag, image) end
      videos[key] = nil
    else
      unpaired = unpaired + #still_list
    end
  end
  for _, video_list in pairs(videos) do
    unpaired = unpaired + #video_list
  end

  dt.print(string.format(
    _("livephoto_pair: tagged %d pair(s), %d unpaired file(s) left alone"),
    pairs_found, unpaired))
end

local function destroy()
  dt.destroy_event("livephoto_pair", "shortcut")
  dt.gui.libs.image.destroy_action("livephoto_pair")
end

script_data.destroy = destroy

dt.gui.libs.image.register_action(
  "livephoto_pair", _("tag Live Photo pairs"),
  function(event, images) tag_pairs(images) end,
  _("tag Apple Live Photo still/video pairs in the selection")
)

dt.register_event(
  "livephoto_pair", "shortcut",
  function(event, shortcut) tag_pairs(dt.gui.action_images) end,
  _("tag Apple Live Photo still/video pairs in the selection")
)

return script_data
