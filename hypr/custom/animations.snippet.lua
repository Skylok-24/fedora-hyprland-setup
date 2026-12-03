-- Snappier window animations (fullscreen / move / resize): 0.3 s -> 0.15 s
hl.animation({ leaf = "windowsMove", enabled = true, speed = 1.5, bezier = "standardDecel", style = "slide" })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 2,   bezier = "emphasizedDecel", style = "popin 80%" })
hl.animation({ leaf = "fadeIn",      enabled = true, speed = 2,   bezier = "emphasizedDecel" })
