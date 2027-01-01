#!/usr/bin/python3
"""Native Network form transport. No GTK dialog is displayed. The installed
provider's actual editor still validates/normalizes every submitted field.
Only the existing exact inactive save owner can commit a reviewed profile."""
import json, os, sys, re, subprocess
from pathlib import Path
import vpn_editor as owner
import vpn_native_schema as schema
import vpn_crl_directory as crl

def cipher_options():
    # Same installed OpenVPN utility used by its provider's cipher combo.
    for path in ("/usr/sbin/openvpn","/usr/bin/openvpn","/sbin/openvpn"):
        if not Path(path).is_file():continue
        try:
            data=subprocess.check_output([path,"--show-ciphers"],cwd="/",timeout=4,stderr=subprocess.DEVNULL,text=True)
            if len(data)>65536:return []
            options=["none"];ignore=True
            for line in data.splitlines():
                if not line:ignore=not ignore;continue
                if ignore:continue
                token=line.split()[0]
                if re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,80}",token) and token not in options:options.append(token)
            return options
        except (OSError,subprocess.SubprocessError,UnicodeError):return []
    return []

def presented_value(connection,field):
    if field["kind"]=="notice":return field["default"]
    data=owner.vpn_data(connection);key=field["key"]
    if field.get("scope")=="connection":return connection.get_setting_connection().get_interface_name() or ""
    if field.get("secretFlag"):
        # libnm serializes default flags as absent or zero.
        return data.get(key,"0")
    if field.get("compound") in ("tls-name-mode","tls-name-value"):
        if data.get("verify-x509-name"):
            prefix,sep,name=data["verify-x509-name"].partition(":")
            mode=prefix if sep and prefix in ("subject","name","name-prefix") else "subject"
            text=name if sep else prefix
        elif data.get("tls-remote"):mode="legacy";text=data["tls-remote"]
        else:mode="none";text=""
        return mode if field["compound"]=="tls-name-mode" else text
    if field.get("compound")=="compression":
        if data.get("compress") in ("lzo","lz4","lz4-v2","yes"):return data["compress"]
        return {"yes":"lzo","no-by-default":"legacy-no","adaptive":"legacy-adaptive"}.get(data.get("comp-lzo"),"")
    if field.get("compound")=="crl":
        return "file" if data.get("crl-verify-file") else "directory" if data.get("crl-verify-dir") else "none"
    if field.get("compound")=="tls-auth":
        return next((k for k in ("ta","tls-crypt","tls-crypt-v2") if data.get(k)),"none")
    if field.get("compound")=="encryption":
        return "weak" if data.get("Enable Single DES")=="yes" else "none" if data.get("Enable no encryption")=="yes" else "secure"
    observed=data.get(key,"")
    if not observed and field.get("emptyEquivalent"):return field["emptyEquivalent"]
    return observed

def fields_for(mode, Gtk, widget,original=None):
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
    if family=="openvpn":
        choices=cipher_options()
        for f in fields:
            if f.get("runtimeChoices")=="CIPHER":f["options"]=choices.copy()
    if original is not None:
        for f in fields:
            if f["kind"] in ("secret","notice") or f["kind"]=="path" and not f.get("editableExisting") or f.get("lockedOnEdit"):
                f["locked"]=True
                if f["kind"] not in ("secret","path","notice"):f["default"]=presented_value(original,f) or f["default"]
            else:
                f["default"]=presented_value(original,f) or f["default"]
                if f.get("runtimeChoices")=="CIPHER" and f["default"] and f["default"] not in f["options"]:f["options"].append(f["default"])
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
    fields=fields_for(mode,Gtk,widget,original)
    baseline=owner.freeze_for_edit(editor,projection) if original is not None else None
    if action=="read":
        return {"code":"READY","fields":fields,"name":projection.get_setting_connection().get_id() if original is not None else ""}
    values=request["values"]
    specs=schema.validate(fields,values,original is not None)
    if original is None:
        # Defaults shown for admitted active credential-storage controls are
        # explicit policy; do not let the provider silently choose storage.
        defaults={f["key"]:f["default"] for f in fields}
        values=dict(values)
        for field in fields:
            if field.get("secretFlag") and field["key"] not in values and schema.visible(field,values,defaults):
                values[field["key"]]=field["default"]
    from enterprise_file_picker import validate as validate_local_file
    values={key:validate_local_file(value) if value and specs[key]["kind"]=="path" else value for key,value in values.items()}
    directory_receipt=None
    if values.get("crl-verify-dir"):
        directory_receipt=crl.inspect(values["crl-verify-dir"])
        values["crl-verify-dir"]=directory_receipt["path"]
    draft=owner.clone(projection)
    vpn=draft.get_setting_vpn()
    if "tls-name-mode" in values or "tls-name-value" in values:
        mode_value=values.get("tls-name-mode",presented_value(projection,specs["tls-name-mode"]))
        text_value=values.get("tls-name-value",presented_value(projection,specs["tls-name-value"]))
        vpn.remove_data_item("tls-remote");vpn.remove_data_item("verify-x509-name")
        if mode_value!="none":
            owner.require(bool(text_value),"INVALID_CONFIGURATION")
            if mode_value=="legacy":vpn.add_data_item("tls-remote",text_value)
            else:vpn.add_data_item("verify-x509-name",mode_value+":"+text_value)
    for key,value in sorted(values.items(),key=lambda pair:0 if specs[pair[0]].get("compound") or pair[0]=="allow-compression" else 1):
        f=specs[key]
        if f["kind"]=="secret":
            if value:
                keeper=next((x for x in fields if x.get("secretFlag")==key),None)
                if keeper:owner.require(values.get(keeper["key"]) in ("0","1"),"SECRET_STORAGE_REQUIRED")
                vpn.add_secret(key,value)
        elif f.get("secretFlag"):
            owner.require(value in ("0","1","2","4"),"INVALID_CONFIGURATION")
            vpn.set_secret_flags(f["secretFlag"],owner.NM.SettingSecretFlags(int(value)))
            if f.get("legacyType"):vpn.add_data_item(f["legacyType"],{"0":"save","1":"save","2":"ask","4":"unused"}[value])
        elif f.get("scope")=="connection":
            draft.get_setting_connection().set_property("interface-name",value or None)
        elif f.get("compound") in ("tls-name-mode","tls-name-value"):continue
        elif f.get("compound")=="compression":
            vpn.remove_data_item("compress");vpn.remove_data_item("comp-lzo")
            if value in ("legacy-no","legacy-adaptive"):
                vpn.add_data_item("comp-lzo","no-by-default" if value=="legacy-no" else "adaptive")
            elif value:vpn.add_data_item("compress",value)
        elif f.get("compound")=="crl":
            if value!="file":vpn.remove_data_item("crl-verify-file")
            if value!="directory":vpn.remove_data_item("crl-verify-dir")
        elif f.get("compound")=="tls-auth":
            # Real key-selection fields follow the chosen mode; no pseudo-key.
            for key_to_clear in ("ta","tls-crypt","tls-crypt-v2"):
                if key_to_clear!=value:vpn.remove_data_item(key_to_clear)
            if value!="ta":vpn.remove_data_item("ta-dir")
        elif key=="allow-compression" and value=="no":
            vpn.remove_data_item("compress");vpn.remove_data_item("comp-lzo")
            vpn.add_data_item(key,value)
        elif f.get("compound")=="encryption":
            vpn.remove_data_item("Enable Single DES");vpn.remove_data_item("Enable no encryption")
            if value=="weak":vpn.add_data_item("Enable Single DES","yes")
            elif value=="none":vpn.add_data_item("Enable no encryption","yes")
        elif value:vpn.add_data_item(key,value)
        else:vpn.remove_data_item(key)
    # The native editor interprets the submitted data/secret flags using the
    # same real provider widget logic, including hidden advanced state.
    plugin2,editor2,widget2=owner.plugin_editor(Gtk,mode,draft)
    edited=owner.clone(draft)
    owner.require(editor2.update_connection(edited),"INVALID_CONFIGURATION")
    secrets=owner.vpn_secrets(edited)
    # Explicit requested values must survive the installed provider. Never
    # silently save only a subset because a plugin version lacks an option.
    for key,value in values.items():
        f=specs[key]
        observed=secrets.get(key,"") if f["kind"]=="secret" else presented_value(edited,f)
        if f["kind"]=="flag" and value=="no" and observed=="":continue
        owner.require(observed==value,"PROVIDER_FIELD_UNSUPPORTED")
    if original is not None:
        changed=set()
        if mode=="vpn-openvpn":
            changed={key for key in values if specs[key]["kind"]=="path"}
            if "tls-auth-mode" in values:changed.update(("ta","tls-crypt","tls-crypt-v2"))
            if "crl-mode" in values:changed.add("crl-verify-file")
        candidate=owner.patch_existing(original,baseline,edited,request["name"],mode,changed)
        materials,refs=owner.capture_existing_materials(candidate,{key for key in values if key in changed and values[key]}) if mode=="vpn-openvpn" else ({},{})
        if "interface-name" in values:
            candidate.get_setting_connection().set_property("interface-name",edited.get_setting_connection().get_interface_name())
            owner.require(candidate.verify(),"INVALID_CONFIGURATION")
    else:candidate,materials=owner.prepare_create(mode,edited,request["name"])
    # Keep exact validated candidate and captured material inside this one
    # worker until explicit approval; never reread selected files on Save.
    def commit():
        if directory_receipt is not None:owner.require(crl.revalidate(directory_receipt),"CRL_DIRECTORY_CHANGED")
        if original is not None:
            code=owner.save_existing_material(native,receipt,mode,original,candidate,materials,refs)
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
            publish({"code":code if code in {"STALE_PROFILE","MODE_CHANGED","INVALID_NAME","INVALID_CONFIGURATION","UNSUPPORTED_SCRIPT","SECRET_REPLACEMENT_REFUSED","MATERIAL_REPLACEMENT_REFUSED","EDITOR_UNAVAILABLE","PROVIDER_FIELD_UNSUPPORTED","OUTCOME_UNKNOWN","INVALID_REQUEST","SECRET_STORAGE_REQUIRED","CRL_DIRECTORY_CHANGED"} else ("OUTCOME_UNKNOWN" if save else "INVALID_CONFIGURATION")})
        except ValueError as e:
            code=str(e)
            publish({"code":"OUTCOME_UNKNOWN" if save else code if code in {"SECRET_STORAGE_REQUIRED","INACTIVE_FIELD","REQUIRED_FIELD","UNKNOWN_OPTION","INVALID_NUMBER","INVALID_CRL_DIRECTORY"} else "INVALID_CONFIGURATION"})
        except Exception:
            publish({"code":"OUTCOME_UNKNOWN" if save else "INVALID_CONFIGURATION"})
if __name__=="__main__":main()
