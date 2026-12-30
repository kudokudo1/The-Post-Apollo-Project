"""Single read-only consumer preview route through the existing Loadout owner."""
# One declared family list, exposed through the archive snapshot as
# review-only capability labels. Import actual adapters only on preview.
_TARGETS = (
    ("lunar-landing", "LUNAR LANDING"),
    ("pretty-kitty", "PRETTY KITTY"),
    ("zellij", "ZELLIJ"),
    ("btop", "BTOP"),
    ("gtk3-light", "GTK3 LIGHT"),
    ("gtk3-dark", "GTK3 DARK"),
    ("gtk4", "GTK4"),
)
TARGETS = tuple(target for target, _ in _TARGETS)


def descriptors():
    return [{"id": target, "label": label, "coverage": "palette-only",
             "canApply": False} for target, label in _TARGETS]


def preview(store, request):
    import consumer_preview_contract as contract
    import profile_store_candidate as owner
    owner.require(owner.keys(request, "operation", "ref", "targetFamily")
                  and request["operation"] == "preview-consumer"
                  and request["targetFamily"] in TARGETS,
                  "UNSUPPORTED_CONSUMER_TARGET")
    ref, target = request["ref"], request["targetFamily"]
    # Reopen the exact current admitted/bundled receipt. Never use arbitrary
    # UI document bytes, an unsaved edit, or a stale named revision.
    document = contract.open_loadout(store, ref)
    if target == "lunar-landing":
        import lunar_landing_preview as adapter
    elif target in ("pretty-kitty", "zellij", "btop"):
        import terminal_consumer_preview as adapter
    else:
        import neon_retro_preview as adapter
    receipt = adapter.preview(document, ref, target)
    owner.require(receipt["sourceRef"] == ref and receipt["targetFamily"] == target
                  and receipt["kind"] == "hologram-consumer-preview"
                  and receipt["reviewRequired"] is True and receipt["canApply"] is False
                  and receipt["activeEligible"] is False, "INVALID_CONSUMER_RECEIPT")
    return {"ok": True, "preview": receipt}
