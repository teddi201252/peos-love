-- make test-love-pad: game controllers in LÖVE 11.5 on PeOS (docs/gamepad-plan.md,
-- phase 5). love.joystick through SDL2's PeOS driver, with the kernel's
-- pretend controller (padfake=1, kernel/input/gamepad_fake.c).
--
-- Every joystick event goes to stderr (the kernel's log) as "lovepads: ...";
-- userland/ports/love/tests/lovepads_check.py reads them. The first time a
-- controller comes, a vibration with the big motor at 0xFACE starts the
-- pretend controller's script (A, the left stick, B with the left trigger,
-- at rest, gone, back); when it comes back, a vibration of 0x6000 on both
-- motors for 0.3 s must reach it and stop. Then the game quits. The window
-- shows the events as they come, the left stick as a dot, the buttons held.

io.stderr:setvbuf("no")
local function say(s) io.stderr:write("lovepads: " .. s .. "\n") end

-- LÖVE gives SDL (Uint16)(v * 65535) of a float: half a step up so the
-- motor gets exactly this value
local function motor(v) return (v + 0.5) / 65535 end
local SCRIPT = 0xFACE   -- the pretend controller's script, not a vibration
local AGAIN = 0x6000

local comes, quit_at, give_up_at = 0, nil, nil
local lines = {}
local font

local function show(s)
    say(s)
    table.insert(lines, s)
    if #lines > 14 then table.remove(lines, 1) end
end

local function yesno(b) return b and "yes" or "no" end

function love.load()
    font = love.graphics.newFont(13)
    give_up_at = love.timer.getTime() + 60
    say("started, " .. love.joystick.getJoystickCount() .. " joystick(s) at start")
end

function love.joystickadded(j)
    comes = comes + 1
    local id = j:getID()
    show(string.format('pad %d came: "%s", gamepad %s, vibration %s, %d axes %d buttons, guid %s',
        id, j:getName(), yesno(j:isGamepad()), yesno(j:isVibrationSupported()), j:getAxisCount(),
        j:getButtonCount(), j:getGUID()))
    -- at rest when it comes: nothing held, the stick in the middle
    show(string.format("pad %d at rest: a %s, leftx %.3f, triggerleft %.3f", id, yesno(j:isGamepadDown("a")),
        j:getGamepadAxis("leftx"), j:getGamepadAxis("triggerleft")))
    if not j:isGamepad() or not j:isVibrationSupported() then return end
    local ok
    if comes == 1 then
        ok = j:setVibration(motor(SCRIPT), 0, 0.3)
        show(string.format("pad %d: vibration 0x%04X asked (%s)", id, SCRIPT, tostring(ok)))
    else
        ok = j:setVibration(motor(AGAIN), motor(AGAIN), 0.3)
        show(string.format("pad %d: vibration 0x%04X asked (%s)", id, AGAIN, tostring(ok)))
        quit_at = love.timer.getTime() + 2   -- the vibration's 0.3 s and its stop, then quit
    end
end

function love.joystickremoved(j)
    show(string.format("pad %d went", j:getID()))
end

function love.gamepadpressed(j, button)
    show(string.format("pad %d %s down", j:getID(), button))
end

function love.gamepadreleased(j, button)
    show(string.format("pad %d %s up", j:getID(), button))
end

function love.gamepadaxis(j, axis, value)
    show(string.format("pad %d %s %.3f", j:getID(), axis, value))
end

function love.update()
    local now = love.timer.getTime()
    if quit_at and now >= quit_at then
        for _, j in ipairs(love.joystick.getJoysticks()) do
            say(string.format("pad %d at the end: a %s, b %s, leftx %.3f, triggerleft %.3f, vibrating %s",
                j:getID(), yesno(j:isGamepadDown("a")), yesno(j:isGamepadDown("b")), j:getGamepadAxis("leftx"),
                j:getGamepadAxis("triggerleft"), yesno(select(1, j:getVibration()) > 0)))
        end
        love.event.quit()
    elseif now >= give_up_at then
        say("gave up after 60 s")
        love.event.quit()
    end
end

function love.draw()
    love.graphics.clear(0.12, 0.13, 0.17)
    love.graphics.setFont(font)
    love.graphics.setColor(0.85, 0.9, 1)
    for i, s in ipairs(lines) do love.graphics.print(s, 12, 8 + (i - 1) * 18) end
    local w, h = love.graphics.getDimensions()
    for _, j in ipairs(love.joystick.getJoysticks()) do
        local cx, cy = w - 60, h - 60
        love.graphics.setColor(0.4, 0.45, 0.55)
        love.graphics.circle("line", cx, cy, 40)
        love.graphics.setColor(0.3, 0.8, 1)
        love.graphics.circle("fill", cx + 40 * j:getGamepadAxis("leftx"), cy + 40 * j:getGamepadAxis("lefty"), 8)
        for k, b in ipairs({ "a", "b", "x", "y" }) do
            love.graphics.setColor(j:isGamepadDown(b) and { 0.3, 1, 0.5 } or { 0.3, 0.3, 0.35 })
            love.graphics.rectangle("fill", w - 200 + (k - 1) * 26, h - 30, 20, 20)
        end
    end
end

function love.quit()
    say("quit")
end
