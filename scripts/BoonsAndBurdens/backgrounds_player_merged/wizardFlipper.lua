---@omw-context player
---@diagnostic disable: undefined-field
local I = require("openmw.interfaces")
local self = require("openmw.self")
local core = require("openmw.core")

I.CharacterTraits.addTrait {
    id = "BaB_wizardFlipper",
    type = "background",
    name = "Flipped a Wizard",
    description = (
        "You were sitting in a tavern one day, drowning your sorrows in alcohol. " ..
        "Suddenly, a wizard walks in, sits down next to you, and starts spinning yarns about his adventures. " ..
        "Five minutes pass, then 15, 30, an hour... and he just keeps on rattling on and on and on. " ..
        "At some point, your patience finally snapped, and you told him to shut his trap. Naturally, he took offense. " ..
        "Now, you've got a whole bunch of stories of your own - plenty to keep you telling tales to your heart's content.\n" ..
        "\n" ..
        "> You are comically small"
    ),
    doOnce = function()
        local speed = self.type.stats.attributes.speed(self)
        speed.base = speed.base + 300
    end,
    onLoad = function()
        core.sendGlobalEvent("BoonsAndBurdens_setScale", { object = self, scale = 0.25 })
    end,
}
