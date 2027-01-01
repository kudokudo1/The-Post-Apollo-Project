# PX-9 Optical stereo meter

The meter reads the **existing dedicated Optical Line Out**, not the
system default speaker, mic, PX-6 mix, disc file, or another player.
A Library audio disc or exact PX-7/Credenza audio take must be playing
under the existing Optical owner. The meter does not start playback,
alter line gain, modify the queue, or renew the recording-take lease.

The existing owner's private export (lock, epoch, sink id/name/serial
and distinct FL/FR monitor ports) admits the read-only monitor. The
new PX9 helper uses a unique passive, no-fallback/reconnect/move
capture stream and verifies the real PipeWire client credentials and
both exact monitor links before emitting each pair of normalized
peaks. It retains only bounded in-memory complete PCM frames and
writes numeric 0–1000 L/R observations to its private child pipe.
There is no audio file or playback from the monitor. No zero is
reported from an empty PCM interval.

The presentation separately requires the exact playing seat receipt,
existing source observation (local playing observation 800 ms),
visible meter, no mutating operation or eject, and current bus epoch.
Changed/missing owner, seat, or status withdraws the observation.
The UI clears after 500 ms without numeric samples, and after 1800 ms
without a renewed playback-owner observation. Commands through the
PX9 face withdraw the meter immediately; an external source-state
change is observed at the existing polling boundary, not claimed
instantaneous. A failed monitor does not spin-restart on the same
unchanged playing receipt. The bar is a -48 dBFS peak scale, not an
analog RMS/VU calibration. It is cold with unavailable signal;
measured silence uses actual complete silent PCM frames.

A DVD uses a separate Qt media/HDMI owner. This lane has no exact
stereo PCM readback from that owner, so its meter remains unavailable
rather than showing Optical Line Out or default speaker activity.

## Private qualification

The following use only generated tones/silence, disposable PipeWire,
MPD and private headless Sway. The mounted fixture substitutes the
private non-systemd owner's verified probe (actual socket peer and
exact export); the existing transport, visible meter and numeric
collector run normally.

- `bash tests/media/run_px9_optical_peak_private.sh`
- `PA_PX9_METER_MOUNTED=1 PA_PX9_METER_WIDTH=520 bash tests/media/run_px9_optical_peak_private.sh`
- `PA_PX9_METER_MOUNTED=1 PA_PX9_METER_SOURCE=take PA_PX9_METER_WIDTH=360 bash tests/media/run_px9_optical_peak_private.sh`

The isolated tests cover independent L/R, frame boundaries, real
silence, stale epoch and replacement owner, exact child retirement;
mounted tests cover actual transport keys, pause, eject, independent
seats, and stale observation withdrawal. No personal or live audio,
hardware output, system default changes, external signal or DVD
metering is qualified by these tests.
