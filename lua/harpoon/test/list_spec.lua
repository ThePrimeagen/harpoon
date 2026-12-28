local List = require("harpoon.list")
local Config = require("harpoon.config")
local utils = require("harpoon.utils")
local eq = assert.are.same

describe("list", function()
    it("decode", function()
        local config = Config.merge_config({
            foo = {
                decode = function(item)
                    -- split item on :
                    local parts = vim.split(item, ":")
                    return {
                        value = parts,
                        context = nil,
                    }
                end,

                display = function(item)
                    return table.concat(item.value, "---")
                end,
            },
        })
        local list_config = Config.get_config(config, "foo")

        local list = List.decode(list_config, "foo", {
            "foo:bar",
            nil,
            [3] = "baz:qux",
        })
        local displayed = list:display()

        eq(displayed, {
            "foo---bar",
            "",
            "baz---qux",
        })
    end)

    it("select_with_nil", function()
        local foo_selected = nil
        local bar_selected = nil

        local config = Config.merge_config({
            foo = {
                select_with_nil = true,
                select = function(list_item, _, options)
                    foo_selected = { list_item, options }
                end,
            },
            bar = {
                select = function(list_item, options)
                    bar_selected = { list_item, options }
                end,
            },
        })
        local fooc = Config.get_config(config, "foo")
        local barc = Config.get_config(config, "bar")

        local foo = List.decode(fooc, "foo", {})
        local bar = List.decode(barc, "bar", {})

        foo:select(4, {})
        bar:select(4, {})

        eq({ nil, {} }, foo_selected)
        eq(nil, bar_selected)
    end)

    it("add", function()
        local config = Config.merge_config({
            foo = {
                equals = function(a, b)
                    return a == b
                end,
            },
        })

        local c = Config.get_config(config, "foo")
        local list = List:new(c, "foo", {
            nil,
            nil,
            { three = true },
            { four = true },
        })

        eq(list.items, {
            nil,
            nil,
            { three = true },
            { four = true },
        })
        eq(list:length(), 4)

        local one = { one = true }
        list:add(one)
        eq(list.items, {
            { one = true },
            nil,
            { three = true },
            { four = true },
        })
        eq(list:length(), 4)

        local two = { two = true }
        list:add(two)
        eq(list.items, {
            { one = true },
            { two = true },
            { three = true },
            { four = true },
        })
        eq(list:length(), 4)

        list:add({ five = true })
        eq(list.items, {
            { one = true },
            { two = true },
            { three = true },
            { four = true },
            { five = true },
        })
        eq(list:length(), 5)
    end)

    it("prepend", function()
        local config = Config.merge_config({
            foo = {
                equals = function(a, b)
                    return a == b
                end,
            },
        })

        local c = Config.get_config(config, "foo")
        local list = List:new(c, "foo", {
            { three = true },
            nil,
            nil,
            { four = true },
        })

        eq(list.items, {
            { three = true },
            nil,
            nil,
            { four = true },
        })
        eq(list:length(), 4)

        local one = { one = true }
        list:prepend(one)
        eq(list.items, {
            { one = true },
            { three = true },
            nil,
            { four = true },
        })
        eq(list:length(), 4)

        local two = { two = true }
        list:prepend(two)
        eq(list.items, {
            { two = true },
            { one = true },
            { three = true },
            { four = true },
        })
        eq(list:length(), 4)

        list:prepend({ five = true })
        eq(list.items, {
            { five = true },
            { two = true },
            { one = true },
            { three = true },
            { four = true },
        })
        eq(list:length(), 5)
    end)

    it("remove", function()
        local config = Config.merge_config()
        local c = Config.get_config(config, "foo")
        local list = List:new(c, "foo", {
            { value = "one" },
            nil,
            { value = "three" },
            { value = "four" },
        })

        eq(4, list:length())
        list:remove({ value = "three" })
        eq(4, list:length())
        list:remove({ value = "four" })
        eq(1, list:length())
        eq({
            { value = "one" },
        }, list.items)
    end)

    it("remove #653 bug", function()
        local config = Config.merge_config()
        local c = Config.get_config(config, "foo")
        local list = List:new(c, "foo", {
            { value = "one" },
        })
        list:remove_at(1)
        eq(0, list:length())
    end)

    it("remove_at", function()
        local config = Config.merge_config()
        local c = Config.get_config(config, "foo")
        local list = List:new(c, "foo", {
            { value = "one" },
            nil,
            { value = "three" },
            { value = "four" },
        })

        eq(4, list:length())
        list:remove_at(3)

        eq(4, list:length())
        eq({
            { value = "one" },
            nil,
            nil,
            { value = "four" },
        }, list.items)

        list:remove_at(4)
        eq(1, list:length())
        eq({
            { value = "one" },
        }, list.items)
    end)

    it("replace_at", function()
        local config = Config.merge_config()
        local c = Config.get_config(config, "foo")
        local list = List:new(c, "foo")

        list:replace_at(3, { value = "threethree" })
        eq(3, list:length())
        eq({
            nil,
            nil,
            { value = "threethree" },
        }, list.items)

        list:replace_at(4, { value = "four" })
        eq(4, list:length())
        eq({
            nil,
            nil,
            { value = "threethree" },
            { value = "four" },
        }, list.items)

        list:replace_at(1, { value = "one" })
        eq(4, list:length())
        eq({
            { value = "one" },
            nil,
            { value = "threethree" },
            { value = "four" },
        }, list.items)

        list:replace_at(2, { value = "one" })
        eq(4, list:length())
        eq({
            nil,
            { value = "one" },
            { value = "threethree" },
            { value = "four" },
        }, list.items)

        list:replace_at(5, { value = "one" })
        eq(5, list:length())
        eq({
            nil,
            nil,
            { value = "threethree" },
            { value = "four" },
            { value = "one" },
        }, list.items)
    end)

    it("resolve_displayed", function()
        local config = Config.merge_config()
        local c = Config.get_config(config, "foo")
        local list = List:new(c, "foo", {
            nil,
            nil,
            { value = "threethree" },
        })

        eq(3, list:length())

        list:resolve_displayed({
            "",
            "",
            "",
            "threethree",
        }, 4)

        eq(4, list:length())
        eq({
            nil,
            nil,
            nil,
            { value = "threethree" },
        }, list.items)

        list:resolve_displayed({
            "oneone",
            "",
            "",
            "threethree",
        }, 4)

        eq(4, list:length())
        eq({
            { value = "oneone", context = { row = 1, col = 0 } },
            nil,
            nil,
            { value = "threethree" },
        }, list.items)
    end)

    it("resolve_displayed edge cases and custom equals", function()
        local config = Config.merge_config()
        local c = Config.get_config(config, "foo")
        local first_a = { value = "a", context = { row = 10, col = 1 } }
        local second_a = { value = "a", context = { row = 20, col = 2 } }
        local item_b = { value = "b", context = { row = 5, col = 3 } }
        local list = List:new(c, "foo", {
            first_a,
            item_b,
            nil,
            second_a,
        })

        list:resolve_displayed({
            "b",
            " \t ",
            "a",
            "a",
            "new_file",
        }, 5)

        eq(5, list:length())
        eq({
            item_b,
            nil,
            first_a,
            nil,
            { value = "new_file", context = { row = 1, col = 0 } },
        }, list.items)
        assert.are.equal(first_a, list.items[3])

        local custom_cfg = Config.merge_config({
            ci = {
                equals = function(a, b)
                    if a == nil and b == nil then
                        return true
                    elseif a == nil or b == nil then
                        return false
                    end
                    return string.lower(a.value) == string.lower(b.value)
                end,
            },
        })
        local ci_c = Config.get_config(custom_cfg, "ci")
        local upper_a = { value = "Alpha", context = { row = 1, col = 0 } }
        local lower_a = { value = "alpha", context = { row = 2, col = 0 } }
        local ci_list = List:new(ci_c, "ci", { upper_a, lower_a })

        ci_list:resolve_displayed({ "Alpha", "alpha" }, 2)
        eq(2, ci_list:length())
        eq({ upper_a, nil }, ci_list.items)
    end)

    it("get_by_value with sparse holes", function()
        local config = Config.merge_config()
        local c = Config.get_config(config, "foo")
        local item_b = { value = "b", context = { row = 2, col = 0 } }
        local list = List:new(c, "foo", {
            nil,
            item_b,
            nil,
            { value = "b", context = { row = 9, col = 0 } },
        })

        local got, idx = list:get_by_value("b")
        assert.are.equal(item_b, got)
        eq(2, idx)
        eq(nil, list:get_by_value("missing"))
    end)

    it("utils.is_white_space", function()
        eq(true, utils.is_white_space(""))
        eq(true, utils.is_white_space("   "))
        eq(true, utils.is_white_space(" \t\r\n "))
        eq(false, utils.is_white_space("a"))
        eq(false, utils.is_white_space("  a  "))
    end)
end)
