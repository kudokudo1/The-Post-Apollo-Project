# Media Deck socket and cable identity

- The bottom Hi-Fi jack is Deck Out. Its normal output picker stays
  independent from the Receiver's source display.
- The Receiver has seven exterior rings total. The top four remain stereo
  inputs with the existing IDs receiver:in-1 through receiver:in-4.
  The private PX-7 trial cannot use positions 5–7 as destinations.
- The bottom three rings hold the exterior sends for separate visual
  patches. Their initial associations are `receiver:send-1` → LIB,
  `receiver:send-2` → RAD, and `receiver:send-3` → EMP. The full runs remain
  visible while both panels are open. Otherwise, the visible end tucks under
  the deck. Any of the three send plugs can be pulled and reseated without
  changing the patch. Mode changes never fade or move the runs. EMP indicates
  a control relationship, not an audio send.
- No audio is started, copied, or moved by this UI. The hardware-free pilot
  and explicitly enabled PX-7 receiver trial are separate.

## Configurable sockets later

Keep permanent physical IDs separate from assigned source and role. Extend
the catalogue with saved, validated assignments rather than deriving a
socket's function from its position, label, or the deck's current mode.
Validate the signal type, allowed directions, duplicate occupancy, and
self/feedback loops before applying a patch. Preserve the prior assignment
if the selected endpoint is missing; never fall back to the desktop output.
Change visibility independently of assignments.

## Sidecar speaker direction

- The fixed PX-7 front grille opens Record Source. The detachable PX-7
  speaker opens the existing saved-take output picker; it never opens the mic.
- The desired PX-6 speaker signal is a dedicated fader mix, not a copy of a
  physical output. SYS belongs in that mix as an independently mutable channel.
  When the mix is enabled, SYS should contain desktop playback not already
  assigned to another strip; don't tap the default sink monitor, which could
  count those streams twice or feed the mixer output back into itself.
- The ordinary SYS control still adjusts the desktop sink. The private PX-6
  pilot instead provisions six independent stereo returns into one speaker bus
  and binds the faders to exact loopback IDs published by its disposable host.
  Its native tests witness a mixed REC/LIB/SYS output, lower SYS alone, mute SYS
  while REC/LIB remain, and play SYS alone; the desktop default is unchanged.
  No production capture, source assignment, mix monitor, or hardware output
  activation is enabled by this pilot.
