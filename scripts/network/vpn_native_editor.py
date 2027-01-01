#!/usr/bin/python3
"""Native Network form transport. No GTK dialog is displayed. The installed
provider's actual editor still validates/normalizes every submitted field.
Only the existing exact inactive save owner can commit a reviewed profile."""
import json, os, sys
import vpn_editor as owner
import vpn_native_schema as schema

def fields_for(mode, Gtk, widget):
    family,_=owner.inventory.MODES[mode]
    fields=[dict(f) for f in schema.SCHEMAS[family]]
    if family=="openconnect":
        combo=owner.by_id(Gtk,widget,"token_mode")
        rows=list(combo.get_model()) if combo is not None else []
        modes=[str(r[1]) for r in rows]
        manual=[str(r[1]) for r in rows if r[3]]
        mca=owner.by_id(Gtk,widget,"mca_cert_chooser")
        fields=[f for f in fields if f.get("conditional")!="MCA" or mca is not None and mca.get_visible()]
        for f in fields:
            if f["key"]=="stoken_source":
                f["options"]=modes
                f["default"]=str(rows[0][1]) if rows else ""
            elif f["key"]=="stoken_string":f["tokenModes"]=manual
        fields=[f for f in fields if f["key"]!="stoken_string" or manual]
    return fields

def run(request):
    owner.require(type(request) is dict and set(request)=={"action","mode","receipt","name","values"},"INVALID_REQUEST")
    action=request["action"];mode=request["mode"];receipt=request["receipt"]
    owner.require(action in ("read","review") and mode in owner.inventory.MODES,"INVALID_REQUEST")
    Gtk=owner.gtk_init()
    native=owner.profiles.Native()
    original=None
    if receipt is not None:
        original,_=owner.exact_row(native,mode,receipt)
        projection=owner.editor_projection(original)
    else:projection=owner.make_connection(mode)
    plugin,editor,widget=owner.plugin_editor(Gtk,mode,projection)
    fields=fields_for(mode,Gtk,widget)
    baseline=owner.freeze_for_edit(editor,projection) if original is not None else None
    if action=="read":
        data=owner.vpn_data(projection)
        for f in fields:
            if original is not None:
                if f["kind"] in ("secret","path"):
                    f["locked"]=True
                else:
                    f["default"]=data.get(f["key"],"")
        return {"code":"READY","fields":fields,"name":projection.get_setting_connection().get_id() if original is not None else ""}
    values=request["values"]
    specs=schema.validate(fields,values,original is not None)
    from enterprise_file_picker import validate as validate_local_file
    values={key:validate_local_file(value) if value and specs[key]["kind"]=="path" else value for key,value in values.items()}
    draft=owner.clone(projection)
    vpn=draft.get_setting_vpn()
    for key,value in values.items():
        f=specs[key]
        if f["kind"]=="secret":
            if value:vpn.add_secret(key,value)
        elif value:vpn.add_data_item(key,value)
        else:vpn.remove_data_item(key)
    # The native editor interprets the submitted data/secret flags using the
    # same real provider widget logic, including hidden advanced state.
    plugin2,editor2,widget2=owner.plugin_editor(Gtk,mode,draft)
    edited=owner.clone(draft)
    owner.require(editor2.update_connection(edited),"INVALID_CONFIGURATION")
    out=owner.vpn_data(edited);secrets=owner.vpn_secrets(edited)
    # Explicit requested values must survive the installed provider. Never
    # silently save only a subset because a plugin version lacks an option.
    for key,value in values.items():
        f=specs[key]
        observed=secrets.get(key,"") if f["kind"]=="secret" else out.get(key,"")
        if f["kind"]=="flag" and value=="no" and observed=="":continue
        owner.require(observed==value,"PROVIDER_FIELD_UNSUPPORTED")
    if original is not None:
        candidate=owner.patch_existing(original,baseline,edited,request["name"],mode);materials={}
    else:candidate,materials=owner.prepare_create(mode,edited,request["name"])
    # Keep exact validated candidate and captured material inside this one
    # worker until explicit approval; never reread selected files on Save.
    def commit():
        if original is not None:
            code=owner.save_existing(native,receipt,mode,original,candidate)
        else:code=owner.importer.save_with_material(candidate,materials,native)
        return {"code":code}
    return {"code":"REVIEWED","materialCount":len(materials),"editing":original is not None},commit

def main():
    # Suppress provider diagnostic streams as in the canonical owner. The
    # bounded form request is stdin, never argv, logs or returned credentials.
    output=os.dup(1)
    with open(os.devnull,"wb") as sink:
        os.dup2(sink.fileno(),1);os.dup2(sink.fileno(),2)
    save=False
    with os.fdopen(output,"w") as out:
        def publish(result):
            out.write(json.dumps(result)+"\n");out.flush()
        try:
            raw=sys.stdin.buffer.readline(131073)
            if len(raw)>131072:raise ValueError()
            request=json.loads(raw)
            result=run(request)
            if isinstance(result,tuple):
                review,commit=result
                publish(review)
                decision=json.loads(sys.stdin.buffer.readline(1024) or b'null')
                if decision!={"action":"commit"}:
                    publish({"code":"CANCELLED"});return
                save=True
                result=commit()
            publish(result)
        except owner.Refused as e:
            code=str(e)
            publish({"code":code if code in {"STALE_PROFILE","MODE_CHANGED","INVALID_NAME","INVALID_CONFIGURATION","UNSUPPORTED_SCRIPT","SECRET_REPLACEMENT_REFUSED","MATERIAL_REPLACEMENT_REFUSED","EDITOR_UNAVAILABLE","PROVIDER_FIELD_UNSUPPORTED","OUTCOME_UNKNOWN","INVALID_REQUEST"} else ("OUTCOME_UNKNOWN" if save else "INVALID_CONFIGURATION")})
        except Exception:
            publish({"code":"OUTCOME_UNKNOWN" if save else "INVALID_CONFIGURATION"})
if __name__=="__main__":main()
