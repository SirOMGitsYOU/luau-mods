-- QoL Enhancements (https://github.com/clintxs/acnh-qol-enhancements, 3.0.3) in Luau. GPL-2.0, as the original.
for _, feature in { "./amiibo", "./camera", "./card", "./crafting_speed", "./crossing", "./dialogue", "./finds", "./hurry", "./menus", "./pick_up", "./pockets", "./quantity_wrap", "./stacks", "./stars", "./storage", "./swimming" } do
    local good, problem = pcall(require, feature)
    if not good then
        print(`{feature} is off: {problem}`)
    end
end
print("loaded")
