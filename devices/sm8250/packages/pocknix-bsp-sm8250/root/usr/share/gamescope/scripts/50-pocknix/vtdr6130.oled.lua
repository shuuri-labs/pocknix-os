-- No EDID, so this matches on the board id pocknix-steam passes as GAMESCOPE_INTERNAL_DEVICE_ID.
-- Nominal Display P3, unmeasured: without it gamescope assumes sRGB and Steam vibrance oversaturates.
gamescope.config.known_displays.pocknix_vtdr6130_oled = {
    pretty_name = "Visionox VTDR6130 internal OLED",
    colorimetry = {
        r = { x = 0.6800, y = 0.3200 },
        g = { x = 0.2650, y = 0.6900 },
        b = { x = 0.1500, y = 0.0600 },
        w = { x = 0.3127, y = 0.3290 },
    },
    -- The RP6's VTDR6130 values; this panel revision is unmeasured.
    hdr = {
        supported = true,
        eotf = gamescope.eotf.gamma22,
        max_content_light_level = 750,
        max_frame_average_luminance = 375,
        min_content_light_level = 0,
    },
    matches = function(display)
        if (display.device_id == "rp5-visionox" or display.device_id == "rpflip2-visionox") and display.internal and not display.has_edid then
            return 6000
        end
        return -1
    end,
}
