# Fluoroscope // F37 + T7A recovery

The archive is the exact SVG from Kudo's Dec 4 saved chat message, with only the trailing question removed. ViewBox -13 -10 186 100. The hardcoded red security illustration, green signal and THREATS // 799 are artwork, not system facts, and must not be used as live telemetry.

- [Original F37 + T7A SVG](https://chatgpt.com/c/6b1253aa-87e8-83e9-a9b0-3fededbe9cf1?messageId=fbc84413-b3a6-4c05-adef-51b5f485aa4d)
- [Animation checkpoint](https://chatgpt.com/c/6b1253aa-87e8-83e9-a9b0-3fededbe9cf1?messageId=27a7d88c-e787-4729-bd46-9cc08bf4848c)
- [T7A foreground layering decision](https://chatgpt.com/c/6b0b6726-9fb0-83ea-8d64-9b7b50feca38?messageId=669a92fd-0e32-48f0-9957-de6f034c1f3f)

The runtime chassis retains the original white-magenta geometry. Kudo's current direction and the archived animation checkpoint specify left cyan Diagnostics and right orange Refresh: these cuff colors are corrected in the runtime asset only. The semantic frame, permanent grid, 15px telemetry rail, text and foreground waveform are separate QML rendering layers. The supplied static artwork remains immutable.

The QML component is an artwork base, not a measurement collector or replacement for existing controls. Its default is UNVERIFIED, no fabricated data and no running animation. Set evidenceAvailable, diagnosticState (live/scanning/reviving/stalled/offline/unverified), signalPoints (F37 coordinate pairs), and optional telemetryLabel/telemetryValue from an actual owner. Signal points may cross the primary area's lower border into the rail. Colors are semantic inputs; an owner can choose green for genuine activity. The design preview is explicit and marked PREVIEW // EXAMPLE; it is not data. A trace runs visibly for 1.8 seconds, fades for another 65% of that time, and only draws already traversed segments. It stops when the item is hidden, powered off or has no usable data. No polling or background child process.

The left/right signals are opt-in by diagnosticEnabled and refreshEnabled; no automatic binding to real actions. Future owner-specific Hospital reporting and native telemetry integration can use this base after visual acceptance. No system-wide replacement or live deployment in this change.

The two complete supplemental LIVE and SCANNING F37 SVG studies are preserved exactly in the archive from [state artwork](https://chatgpt.com/c/6b1253aa-87e8-83e9-a9b0-3fededbe9cf1?messageId=cb7bc468-0bd3-41a2-b1c8-340f25e17083). The retrieved message ends in a partially returned additional SVG; it is not reconstructed or represented as recovered artwork. The runtime does not simulate any of these states unless explicitly put in illustrative preview.
