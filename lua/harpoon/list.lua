local Logger = require("harpoon.logger")
local utils = require("harpoon.utils")
local Extensions = require("harpoon.extensions")
local Config = require("harpoon.config")

local function guess_length(arr)
    local last_known = #arr
    for i = 1, 20 do
        if arr[i] ~= nil and last_known < i then
            last_known = i
        end
    end

    return last_known
end

local function determine_length(arr, previous_length)
    local idx = 0
    for i = previous_length, 1, -1 do
        if arr[i] ~= nil then
            idx = i
            break
        end
    end
    return idx
end

--- @class HarpoonNavOptions
--- @field ui_nav_wrap? boolean

---@param items any[]
---@param element any
---@param config HarpoonPartialConfigItem?
local function index_of(items, length, element, config)
    local equals = config and config.equals
        or function(a, b)
            return a == b
        end
    local index = -1
    for i = 1, length do
        local item = items[i]
        if equals(element, item) then
            index = i
            break
        end
    end

    return index
end

---@param arr any[]
---@param value any
---@return number
local function prepend_to_array(arr, value)
    local idx = 1
    local prev = value
    while true do
        local curr = arr[idx]
        arr[idx] = prev
        if curr == nil then
            break
        end
        prev = curr
        idx = idx + 1
    end
    return idx
end

--- @class HarpoonItem
--- @field value string
--- @field context any

--- @class HarpoonList
--- @field config HarpoonPartialConfigItem
--- @field name string
--- @field _length number
--- @field _index number
--- @field items HarpoonItem[]
local HarpoonList = {}

HarpoonList.__index = HarpoonList
function HarpoonList:new(config, name, items)
    items = items or {}
    return setmetatable({
        items = items,
        config = config,
        name = name,
        _length = guess_length(items),
        _index = 1,
    }, self)
end

---@return number
function HarpoonList:length()
    return self._length
end

function HarpoonList:clear()
    self.items = {}
    self._length = 0
end

---@param item? HarpoonListItem
---@return HarpoonList
function HarpoonList:append(item)
    print("APPEND IS DEPRECATED -- PLEASE USE `add`")
    return self:add(item)
end

---@param idx number
---@param item? HarpoonListItem
function HarpoonList:replace_at(idx, item)
    item = item or self.config.create_list_item(self.config)
    local current_idx = index_of(self.items, self._length, item, self.config)

    self.items[idx] = item

    if current_idx ~= idx then
        self.items[current_idx] = nil
    end

    if idx > self._length then
        self._length = idx
    else
        self._length = determine_length(self.items, self._length)
    end

    Extensions.extensions:emit(
        Extensions.event_names.REPLACE,
        { list = self, item = item, idx = idx }
    )
end

---@param item? HarpoonListItem
function HarpoonList:add(item)
    item = item or self.config.create_list_item(self.config)

    local index = index_of(self.items, self._length, item, self.config)
    Logger:log("HarpoonList:add", { item = item, index = index })

    if index == -1 then
        local idx = self._length + 1
        for i = 1, self._length + 1 do
            if self.items[i] == nil then
                idx = i
                break
            end
        end

        self.items[idx] = item
        if idx > self._length then
            self._length = idx
        end

        Extensions.extensions:emit(
            Extensions.event_names.ADD,
            { list = self, item = item, idx = idx }
        )
    end

    return self
end

---@return HarpoonList
function HarpoonList:prepend(item)
    item = item or self.config.create_list_item(self.config)
    local index = index_of(self.items, self._length, item, self.config)
    Logger:log("HarpoonList:prepend", { item = item, index = index })
    if index == -1 then
        local stop_idx = prepend_to_array(self.items, item)
        if stop_idx > self._length then
            self._length = stop_idx
        end

        Extensions.extensions:emit(
            Extensions.event_names.ADD,
            { list = self, item = item, idx = 1 }
        )
    end

    return self
end

---@return HarpoonList
function HarpoonList:remove(item)
    item = item or self.config.create_list_item(self.config)
    for i = 1, self._length do
        local v = self.items[i]
        if self.config.equals(v, item) then
            Logger:log("HarpoonList:remove", { item = item, index = i })
            self.items[i] = nil
            if i == self._length then
                self._length = determine_length(self.items, self._length)
            end
            Extensions.extensions:emit(
                Extensions.event_names.REMOVE,
                { list = self, item = item, idx = i }
            )
            break
        end
    end
    return self
end

---@return HarpoonList
function HarpoonList:remove_at(index)
    if self.items[index] then
        Logger:log(
            "HarpoonList:removeAt",
            { item = self.items[index], index = index }
        )
        self.items[index] = nil
        if index == self._length then
            self._length = determine_length(self.items, self._length)
        end
        Extensions.extensions:emit(
            Extensions.event_names.REMOVE,
            { list = self, item = self.items[index], idx = index }
        )
    end
    return self
end

function HarpoonList:get(index)
    return self.items[index]
end

function HarpoonList:get_by_value(value)
    for i = 1, self._length do
        local item = self.items[i]
        if item ~= nil and item.value == value then
            return item, i
        end
    end
    return nil
end

---@param displayed string[]
---@param length number
function HarpoonList:resolve_displayed(displayed, length)
    local new_list = {}

    local list_displayed = self:display()

    local displayed_set = {}
    local displayed_has_nil = false
    for i = 1, self._length do
        local d = displayed[i]
        if d == nil then
            displayed_has_nil = true
        elseif d == d then
            displayed_set[d] = true
        end
    end

    local change = 0
    for i = 1, self._length do
        local v = self.items[i]
        if v == nil then
            if not displayed_has_nil then
                change = change + 1
            end
        elseif not displayed_set[v] then
            change = change + 1
        end
    end

    local first_displayed = {}
    for i = 1, self._length do
        local d = list_displayed[i]
        if d ~= nil and d == d and first_displayed[d] == nil then
            first_displayed[d] = i
        end
    end

    local equals = self.config and self.config.equals
    local use_default_equals = equals == Config.default_equals
    local use_ref_equals = equals == nil
    local seen = {}
    local seen_nil_value = false

    for i = 1, length do
        local v = displayed[i]
        if utils.is_white_space(v) then
            new_list[i] = nil
        else
            local index = first_displayed[v]
            if index == nil then
                local created = self.config.create_list_item(self.config, v)
                new_list[i] = created
                if created ~= nil then
                    if use_default_equals then
                        local val = created.value
                        if val == nil then
                            seen_nil_value = true
                        elseif val == val then
                            seen[val] = true
                        end
                    elseif use_ref_equals and created == created then
                        seen[created] = true
                    end
                end
                change = change + 1
            else
                local item = self.items[index]
                if use_default_equals then
                    if item ~= nil then
                        local val = item.value
                        if val == nil then
                            if not seen_nil_value then
                                new_list[i] = item
                                seen_nil_value = true
                            end
                        elseif val == val then
                            if not seen[val] then
                                new_list[i] = item
                                seen[val] = true
                            end
                        elseif
                            index_of(new_list, length, item, self.config) == -1
                        then
                            new_list[i] = item
                        end
                    end
                elseif use_ref_equals then
                    if item ~= nil then
                        if item == item then
                            if not seen[item] then
                                new_list[i] = item
                                seen[item] = true
                            end
                        elseif
                            index_of(new_list, length, item, self.config) == -1
                        then
                            new_list[i] = item
                        end
                    end
                else
                    local index_in_new_list =
                        index_of(new_list, length, item, self.config)

                    if index_in_new_list == -1 then
                        new_list[i] = item
                    end
                end

                if index ~= i then
                    change = change + 1
                end
            end
        end
    end

    self.items = new_list
    self._length = length
    if change > 0 then
        Extensions.extensions:emit(Extensions.event_names.LIST_CHANGE)
    end
end

function HarpoonList:select(index, options)
    local item = self.items[index]
    if item or self.config.select_with_nil then
        Extensions.extensions:emit(
            Extensions.event_names.SELECT,
            { list = self, item = item, idx = index }
        )
        self.config.select(item, self, options)
    end
end

---
--- @param opts? HarpoonNavOptions
function HarpoonList:next(opts)
    opts = opts or {}

    self._index = self._index + 1
    if self._index > self._length then
        if opts.ui_nav_wrap then
            self._index = 1
        else
            self._index = self._length
        end
    end

    self:select(self._index)
end

---
--- @param opts? HarpoonNavOptions
function HarpoonList:prev(opts)
    opts = opts or {}

    self._index = self._index - 1
    if self._index < 1 then
        if opts.ui_nav_wrap then
            self._index = #self.items
        else
            self._index = 1
        end
    end

    self:select(self._index)
end

--- @return string[]
function HarpoonList:display()
    local out = {}
    for i = 1, self._length do
        local v = self.items[i]
        out[i] = v == nil and "" or self.config.display(v)
    end

    return out
end

--- @return string[]
function HarpoonList:encode()
    local out = {}
    for k, v in pairs(self.items) do
        out[k] = self.config.encode(v)
    end

    return out
end

--- @return HarpoonList
--- @param list_config HarpoonPartialConfigItem
--- @param name string
--- @param items string[]
function HarpoonList.decode(list_config, name, items)
    local list_items = {}
    for k, item in pairs(items) do
        list_items[k] = item ~= vim.NIL and list_config.decode(item) or nil
    end

    return HarpoonList:new(list_config, name, list_items)
end

return HarpoonList
