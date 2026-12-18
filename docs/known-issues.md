# Known issues

Things that are known not to work, or not to work well yet. Something missing from this list?
Ask on the [Discord](https://discord.gg/jEpwudj4Fx) or open an issue.

## Steam and game mode

- **Game mode can take a long time to come up.** On first boot, or after a Steam client update,
  Steam can take a *long* while to get ready, especially when running from an SD card. The
  pocknix wordmark stays on screen while it does; a short black gap before the wordmark appears
  is normal. Leave the device alone and it will get there.
- **Steam's "Add a Non-Steam Game" dialog does not work.** Use **Pocknix Control → Add Game** to add
  one instead.
- **MangoHud costs a little performance.** It is fine for dialing in settings, but turn it off
  for real play. Honestly, consider this a feature: stop staring at the numbers and enjoy the
  game 😃

## Hardware

- **Gyro is new on the RP6, Nova, Odin 2 family and Thor, and only confirmed on the RP6 so far.**
  Other devices see no gyro input yet. On first boot pocknix copies the device's own sensor
  setup off its Android partitions (read only, nothing is changed there); a device whose Android
  partitions were wiped gets no gyro.
