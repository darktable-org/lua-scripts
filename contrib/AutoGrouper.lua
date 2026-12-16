--[[AutoGrouper plugin for darktable

  copyright (c) 2019  Kevin Ertel, 2026 Bill Ferguson
  
  darktable is free software: you can redistribute it and/or modify
  it under the terms of the GNU General Public License as published by
  the Free Software Foundation, either version 3 of the License, or
  (at your option) any later version.
  
  darktable is distributed in the hope that it will be useful,
  but WITHOUT ANY WARRANTY; without even the implied warranty of
  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
  GNU General Public License for more details.
  
  You should have received a copy of the GNU General Public License
  along with darktable.  If not, see <http://www.gnu.org/licenses/>.
]]

--[[About this Plugin
This plugin adds the module "Auto Group" to darktable's lighttable view

----REQUIRED SOFTWARE----
None

----USAGE----
Install: (see here for more detail: https://github.com/darktable-org/lua-scripts )
 1) Copy this file in to your "lua/contrib" folder where all other scripts reside. 
 2) Require this file in your luarc file, as with any other dt plug-in

Set a gap amount in second which will be used to determine when images should no 
longer be added to a group. If an image is more then the specified amount of time
from the last image in the group it will not be added. Images without timestamps 
in exif data will be ignored.

There are two buttons. One allows the grouping to be performed only on the currently
selected images, the other button performs grouping on the entire active collection
]]

local dt = require "darktable"
local du = require "lib/dtutils"

du.check_min_api_version("7.0.0", "AutoGrouper")

local MOD = 'autogrouper'

local gettext = dt.gettext.gettext

local function _(msgid)
  return gettext(msgid)
end

-- return data structure for script_manager

local script_data = {}

script_data.metadata = {
  name = _("auto group"),
  purpose = _("automatically group images by time interval"),
  author = "Kevin Ertel",
  help = "https://docs.darktable.org/lua/stable/lua.scripts.manual/scripts/contrib/AutoGrouper/"
}

script_data.destroy = nil -- function to destory the script
script_data.destroy_method = nil -- set to hide for libs since we can't destroy them commpletely yet, otherwise leave as nil
script_data.restart = nil -- how to restart the (lib) script after it's been hidden - i.e. make it visible again
script_data.show = nil -- only required for libs since the destroy_method only hides them

local Ag = {}
Ag.module_installed = false
Ag.event_registered = false

local GUI = {
  gap =        {},
  selected =   {},
  collection = {}
}

local images_by_time = {}

local function exif_datetime_to_time_struct(exif_datetime)
  local time_struct = {}

  local y, m, d, h, mi, se = string.match(exif_datetime, "(%d-)%:(%d-):(%d-) (%d-):(%d-):(%d+)%.?%d?")

  time_struct.year = tonumber(y)
  time_struct.month = tonumber(m)
  time_struct.day = tonumber(d)
  time_struct.hour = tonumber(h)
  time_struct.min = tonumber(mi)
  time_struct.sec = tonumber(se)

  return time_struct
end

local function group_images(interval)
  local prev_t = 0
  local current_leader = nil
  for k,v in du.spairs(images_by_time) do
    local t = tonumber(k)
    table.sort(v, function(first, second) return first.id < second.id end)
    if (t - prev_t) > interval then
      current_leader = v[1]
    end
    for _, image in ipairs(v) do
      image:group_with(current_leader)
    end
    prev_t = t
  end
  images_by_time = {}
  if dt.gui.libs.global_toolbox.grouping then
    dt.gui.libs.global_toolbox.grouping = false
    dt.control.sleep(50)
    dt.gui.libs.global_toolbox.grouping = true
  end
end

local function sort_images(images)
  for _, image in ipairs(images) do
    local it = tostring(os.time(exif_datetime_to_time_struct(image.exif_datetime_taken)))
    if not images_by_time[it] then
      images_by_time[it] = {}
    end
    table.insert(images_by_time[it], image)
  end
end

local function main(images)

  dt.preferences.write(MOD, 'active_gap', 'integer', GUI.gap.value)
  if #images < 2 then 
    dt.print(_("please select at least 2 images"))
    return
  end

  sort_images(images)
  group_images(GUI.gap.value)

end

local function install_module()
  if not Ag.module_installed then
    dt.print_log("installing module")
    dt.register_lib(
      MOD,    -- Module name
      _('auto group'),    -- name
      true,   -- expandable
      true,   -- resetable
      {[dt.gui.views.lighttable] = {"DT_UI_CONTAINER_PANEL_RIGHT_CENTER", 99}},   -- containers
      dt.new_widget("box"){
        orientation = "vertical",
        GUI.gap,
        GUI.selected,
        GUI.collection
      }
    )
    Ag.module_installed = true
    dt.print_log("module installed")
    dt.print_log("styles module visibility is " .. tostring(dt.gui.libs["styles"].visible))
  end
end

local function destroy()
  dt.gui.libs[MOD].visible = false
end

local function restart()
  dt.gui.libs[MOD].visible = true
end

-- GUI --
temp = dt.preferences.read(MOD, 'active_gap', 'integer')
GUI.gap = dt.new_widget('slider'){
  label = _('group gap [sec.]'),
  tooltip = _('minimum gap, in seconds, between groups'),
  soft_min = 1,
  soft_max = 60,
  hard_min = 1,
  hard_max = 86400,
  step = 1,
  digits = 0,
  value = temp,
  reset_callback = function(self) 
    self.value = 3
  end
}
GUI.selected = dt.new_widget("button"){
  label = _('auto group: selected'),
  tooltip =_('auto group selected images'),
  clicked_callback = function() main(dt.gui.selection()) end
}
GUI.collection = dt.new_widget("button"){
  label = _('auto group: collection'),
  tooltip =_('auto group the entire collection'),
  clicked_callback = function() main(dt.collection) end
}

if dt.gui.current_view().id == "lighttable" then
  install_module()
else
  if not Ag.event_registered then
    dt.register_event(
     "AutoGrouper", "view-changed",
     function(event, old_view, new_view)
      if new_view.name == "lighttable" and old_view.name == "darkroom" then
        install_module()
       end
    end
  )
  Ag.event_registered = true
  end
end

script_data.destroy = destroy
script_data.destroy_method = "hide"
script_data.restart = restart
script_data.show = restart

return script_data
