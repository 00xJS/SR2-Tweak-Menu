-- SR Tweak Menu (Saints Row 2) - Give item.
--
-- Given with inv_item_add_do, the call the missions use for weapons. Tried in the game with every name in drugs.xtbl:
-- it only knows the few that are in items_inventory.xtbl as well. The stores hand out all other food, drink and drugs
-- in code, so SR1's long food and drugs pages have no SR2 version.

local I = {}

local ITEMS = { { "bong", "Bong" }, { "pcp", "PCP" } }

function I.rows(F, G)
  local function give(item, n)
    G.lua("inv_item_add_do(%s, %s, LOCAL_PLAYER, false)", item[1], n)
    return string.format("Given: %d x %s", n, item[2])
  end
  return {
    { id = "items", label = "Items", kind = "page", needs = "player",
      help = "Bong and PCP, for your inventory. The stores' other food and drugs can't be given.",
      open = function()
        local rows = {}
        for i, item in ipairs(ITEMS) do
          rows[i] = { label = item[2], kind = "action", help = "Puts one in your inventory.", run = function() return give(item, 1) end }
        end
        return { title = "Items", rows = rows }
      end },
    { id = "give_item", label = "Give item", kind = "list", items = ITEMS, nosave = true,
      help = "Left / Right picks, Enter puts it in your inventory. The stores' other food and drugs can't be given.",
      run = function(ctx, p, v, it)
        local item = it.items[it.v]
        local count = F.items and F.items.give_item_count
        return give(item, count and count.v or 1)
      end },
    { id = "give_item_count", label = "How many", kind = "value", needs = "none", default = 1, min = 1, max = 10, step = 1,
      v = 1, oneshot = true, nosave = true, fmt = F.fmtint, help = "How many of the item Give item hands you." },
  }
end

return I
