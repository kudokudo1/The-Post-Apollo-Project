# Creation Station / Machine / Input

Input introduces a session-local visual and behavioral editor for the shared
field families, not a provider or data owner. Source references are native
repository implementations rather than imported execution:

- **Prompt:** `components/PromptComposerField.qml` and
  `components/PromptTextEditor.qml` (native multiline TextEdit / compact
  PromptCompactInput). Existing Forest defaults remain exact.
- **Search:** `widgets/hub/ApolloHubNotesMini.qml` uses
  `PromptCompactInput` and the local-search microscope artwork. The
  editable specimen uses that exact input and artwork; the real Notes
  search owner is not attached. Projector's PrismKnowledgeReader and
  CherryHistoryPanel have related query surfaces, with their own owners.
- **Message:** `components/ConversationFeed.qml` (Social's native
  conversationInput, 54px chassis and send affordance). This specimen
  uses the shared compact input with the actual source's visual starting
  values, not a live ConversationFeed or conversation.
- **Cherry:** `widgets/forest/ui2/CherryCompactSurface.qml` and
  `widgets/ForestW.qml` use `PromptComposerRow` and
  `ForestPromptComposerField`; the specimen mounts those actual reusable
  components including the mechanical deck. Model, microphone, attachment
  picker/drop and speech activation are disabled; no Runtime or Forest
  owner is connected.

Each family retains its own local text/style/receipt through mode switches.
Real control changes include width, height, corner radius, border/focus
width, inset, font size, source/Magick font, placeholder, native text and
selection colors, chassis fill and focus/hover/idle ink. Input modes,
microscope, Cherry mechanical deck and optional Submit/Clear/Select All
buttons are configurable where supported. Native single-line Enter submits
only to a local count/length receipt; multiline Enter remains a line
break. Selection and clear use the actual native input. A preview is never
searched, sent to another person or model, recorded, saved, or globally
applied. The Cherry deck keeps its actual source plastic/controls; only
its editable prompt style changes. No new Hologram asset domain or runtime
installation in this first slice.

### Cherry media bay

The Cherry input preset mounts the same PromptAttachmentIngress source through ForestPromptComposerField. The exact mechanical panel includes both upper (10 px) and lower (12 px) slot artworks; the compact non-mechanical source falls back to its paperclip. Visibility and slot recess/rim/upper/lower inks are session-local editable properties. The picker remains unavailable, drops disabled, and no file picker request handler is installed. Native pointer tests assert both slots remain inert and compare the exact edited bay pixels between compact and wide workspaces.
