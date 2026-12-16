# Display calibration

No two displays run at exactly the same speed: a 120 Hz display may really run at 119.9 Hz.
Games, the frame limiter and audio sync all expect the exact rate, so a slow display can cause
an occasional stutter or drift out of sync. Display calibration measures your display and
fine-tunes it to run at the right speed. Once saved, it stays in use after a restart.

It is only offered on devices whose display supports it (the Retroid Pocket 6 and the AYN Odin 3
today). On other devices the Display section is hidden.

## In Pocknix Tools

Open **Pocknix Tools** (game or desktop mode), go to **Calibration** and scroll to **Display**.

- **Calibrate**: measures the display and adjusts it, which takes about 10 to 30 seconds, then
  shows the rate before and after. Keep the screen on while it runs. The new setting is in use
  straight away, but it is not saved yet.
- **Save** or **Discard**: **Save** keeps the new setting, including after a restart.
  **Discard** puts back what you had. So does leaving the Calibration page or closing Pocknix
  Tools: nothing changes unless you save.
- **Faster** and **Slower**: change the setting one step by hand and show the new rate. Use them
  if you want a different result, or if the picture looks washed out or gray (press **Slower**
  until it clears). Then **Save** or **Discard** as above.
- **Reset**: deletes your saved setting and puts the display back to its default.

The display has to be running at the refresh rate you are calibrating. If calibration can't
finish, it stops, puts the display back as it was and tells you why. If it says the rate did
not settle, try again or use **Faster** and **Slower**.

## From a terminal

```bash
pocknix-panel-calibration status --json      # can this display be calibrated, what is saved
pocknix-panel-calibration rate               # the refresh rate right now
sudo pocknix-panel-calibration calibrate     # measure and adjust; then type save or discard
sudo pocknix-panel-calibration step faster   # one step by hand; then type faster, slower, save or discard
sudo pocknix-panel-calibration discard       # put back a setting a stopped calibration left in use
sudo pocknix-panel-calibration reset         # delete the saved setting, back to the default
```

`calibrate` and `step` show no prompt: type the command and press Enter. Ctrl+C discards.

The saved setting is in `/etc/pocknix/panel-calibration.conf`. It is tied to the display model
it was measured on, and it is put back in use every time the device starts.
