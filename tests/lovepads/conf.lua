function love.conf(t)
    t.identity = "lovepads"
    t.window.title = "LÖVE pads"
    t.window.width = 480
    t.window.height = 320
    t.window.resizable = true
    t.window.vsync = 1
    t.modules.physics = false
    t.modules.video = false
    t.modules.audio = false
    t.modules.sound = false
end
