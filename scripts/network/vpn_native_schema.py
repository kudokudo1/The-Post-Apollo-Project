"""Finite native provider fields. Values are the actual NM VPN data keys,
not display names or shell arguments. Provider validates the final candidate."""
def field(key,label,kind="text",group="CONNECTION",options=(),default="",**kw):
    return dict(key=key,label=label,kind=kind,group=group,options=list(options),default=default,**kw)
def choice(key,label,options,group="CONNECTION",default="",**kw):
    return field(key,label,"choice",group,options,default,**kw)
def flag(key,label,group="ADVANCED",**kw):
    return field(key,label,"flag",group,default="no",**kw)
def material(key,label,group="CERTIFICATES",**kw):
    return field(key,label,"path",group,**kw)
def secret(key,label,group="AUTHENTICATION",**kw):
    return field(key,label,"secret",group,**kw)
def numbers(key,label,minimum,maximum,group="ADVANCED",**kw):
    return field(key,label,"number",group,minimum=minimum,maximum=maximum,**kw)
def storage(key,label,secret_key,options=("0","1","2","4"),**kw):
    return field(key,label,"choice","AUTHENTICATION",options,"2",secretFlag=secret_key,lockedOnEdit=True,optionLabels={"0":"SAVE IN PROFILE","1":"SAVE IN SECRET AGENT","2":"ASK ON CONNECT","4":"NOT REQUIRED"},**kw)

OPENCONNECT=(
    field("gateway","Gateway",required=True),
    field("proxy","HTTP / SOCKS proxy"),
    field("useragent","User agent","text","ADVANCED"),
    field("reported_os","Reported OS","text","ADVANCED"),
    material("cacert","CA certificate",editableExisting=True),
    material("usercert","User certificate",editableExisting=True),
    material("userkey","Private key",editableExisting=True),
    material("mcacert","Machine certificate",conditional="MCA",editableExisting=True),
    material("mcakey","Machine private key",conditional="MCA",editableExisting=True),
    flag("pem_passphrase_fsid","Derive passphrase from filesystem ID"),
    flag("prevent_invalid_cert","Prevent accepting invalid certificates"),
    flag("disable_udp","Disable UDP"),
    choice("stoken_source","Token mode",(),"AUTHENTICATION",default="disabled",lockedOnEdit=True),
    field("enable_csd_trojan","CSD / host checker (executable wrappers refused)","notice","ADVANCED",default="NOT AVAILABLE"),
    secret("stoken_string","Token secret",conditional="TOKEN"),
)
OPENVPN=(
    field("remote","Gateway",required=True),
    choice("connection-type","Authentication",("tls","password","password-tls","static-key"),"AUTHENTICATION","tls",lockedOnEdit=True),
    field("username","Username","text","AUTHENTICATION",when={"connection-type":["password","password-tls"]}),
    storage("password-flags","Password storage","password",when={"connection-type":["password","password-tls"]}),
    secret("password","Password",when={"connection-type":["password","password-tls"]}),
    storage("cert-pass-flags","Private key password storage","cert-pass",when={"connection-type":["tls","password-tls"]}),
    secret("cert-pass","Private key password",when={"connection-type":["tls","password-tls"]}),
    material("ca","CA certificate",editableExisting=True,when={"connection-type":["tls","password","password-tls"]}),
    material("cert","User certificate",editableExisting=True,when={"connection-type":["tls","password-tls"]}),
    material("key","Private key",editableExisting=True,when={"connection-type":["tls","password-tls"]}),
    material("static-key","Static key",editableExisting=True,when={"connection-type":["static-key"]}),
    choice("static-key-direction","Static key direction",("0","1"),"CERTIFICATES",when={"connection-type":["static-key"]}),
    field("remote-ip","Remote IP",when={"connection-type":["static-key"]}),field("local-ip","Local IP",when={"connection-type":["static-key"]}),
    numbers("port","Port",1,65535),numbers("reneg-seconds","Renegotiation seconds",0,604800),
    choice("allow-compression","Allow compression",("no","asym","yes"),"ADVANCED","no"),
    choice("compression-choice","Compression algorithm",("lzo","lz4","lz4-v2","yes","legacy-no","legacy-adaptive"),"ADVANCED",when={"allow-compression":["asym","yes"]},compound="compression",optionLabels={"yes":"AUTOMATIC","legacy-no":"LEGACY LZO OFF","legacy-adaptive":"LEGACY LZO ADAPTIVE"}),
    flag("proto-tcp","Use TCP"),field("dev","Device name","text","ADVANCED"),
    choice("dev-type","Device type",("tun","tap"),"ADVANCED"),
    numbers("tunnel-mtu","Tunnel MTU",1,65535),numbers("fragment-size","Fragment size",0,65535),
    flag("mssfix","Restrict TCP MSS"),
    flag("remote-random","Randomize remote hosts"),flag("allow-pull-fqdn","Allow pulled host names"),flag("remote-random-hostname","Randomize hostname"),
    flag("tun-ipv6","IPv6 tunnel"),flag("float","Accept changed peer address"),
    numbers("ping","Ping seconds",1,65535),numbers("ping-exit","Ping exit seconds",1,65535),
    numbers("ping-restart","Ping restart seconds",1,65535),numbers("max-routes","Maximum routes",0,100000000),
    choice("cipher","Cipher",(),"SECURITY",runtimeChoices="CIPHER"),
    choice("auth","HMAC authentication",("none","RSA-MD4","MD5","SHA1","SHA224","SHA256","SHA384","SHA512","RIPEMD160"),"SECURITY"),
    numbers("keysize","Cipher key size",1,65535,"SECURITY"),flag("ncp-disable","Disable negotiable ciphers","SECURITY"),
    field("data-ciphers","Data ciphers","text","SECURITY"),
    choice("data-ciphers-fallback","Fallback data cipher",(),"SECURITY",runtimeChoices="CIPHER"),
    choice("crl-mode","Certificate revocation list",("none","file","directory"),"SECURITY","none",compound="crl",optionLabels={"none":"NOT CONFIGURED","file":"CRL FILE","directory":"LIVE CRL DIRECTORY"}),
    material("crl-verify-file","CRL file","SECURITY",editableExisting=True,when={"crl-mode":["file"]}),
    field("crl-verify-dir","Live externally maintained revocation directory","directory","SECURITY",editableExisting=True,when={"crl-mode":["directory"]}),
    choice("tls-name-mode","Certificate name verification",("none","subject","name","name-prefix","legacy"),"SECURITY","none",compound="tls-name-mode",optionLabels={"none":"DO NOT VERIFY NAME","subject":"EXACT SUBJECT","name":"EXACT NAME","name-prefix":"NAME PREFIX","legacy":"PARTIAL SUBJECT (LEGACY)"}),
    field("tls-name-value","Certificate name or subject","text","SECURITY",compound="tls-name-value",when={"tls-name-mode":["subject","name","name-prefix","legacy"]}),
    choice("remote-cert-tls","Remote certificate role",("server","client"),"SECURITY"),
    choice("ns-cert-type","Netscape certificate role",("server","client"),"SECURITY"),
    choice("tls-auth-mode","TLS key mode",("none","ta","tls-crypt","tls-crypt-v2"),"SECURITY","none",compound="tls-auth",optionLabels={"ta":"TLS AUTHENTICATION","tls-crypt":"TLS CRYPT","tls-crypt-v2":"TLS CRYPT V2","none":"NO TLS KEY"}),
    material("ta","TLS authentication key","SECURITY",editableExisting=True,when={"tls-auth-mode":["ta"]}),
    choice("ta-dir","TLS key direction",("0","1"),"SECURITY",when={"tls-auth-mode":["ta"]}),
    material("tls-crypt","TLS crypt key","SECURITY",editableExisting=True,when={"tls-auth-mode":["tls-crypt"]}),
    material("tls-crypt-v2","TLS crypt v2 key","SECURITY",editableExisting=True,when={"tls-auth-mode":["tls-crypt-v2"]}),
    material("extra-certs","Extra certificates","SECURITY",editableExisting=True),
    field("tls-cipher","TLS cipher","text","SECURITY"),
    choice("tls-version-min","Minimum TLS version",("1.0","1.1","1.2","1.3"),"SECURITY"),
    flag("tls-version-min-or-highest","Use highest if minimum unsupported","SECURITY"),
    choice("tls-version-max","Maximum TLS version",("1.0","1.1","1.2","1.3"),"SECURITY"),
    choice("proxy-type","Proxy type",("http","socks"),"PROXY"),field("proxy-server","Proxy server","text","PROXY",when={"proxy-type":["http","socks"]}),
    numbers("proxy-port","Proxy port",0,65535,"PROXY",when={"proxy-type":["http","socks"]}),flag("proxy-retry","Retry proxy","PROXY",when={"proxy-type":["http","socks"]}),
    field("http-proxy-username","Proxy username","text","PROXY",when={"proxy-type":["http"]}),
    storage("http-proxy-password-flags","Proxy password storage","http-proxy-password",when={"proxy-type":["http"]}),secret("http-proxy-password","Proxy password","PROXY",when={"proxy-type":["http"]}),
    choice("mtu-disc","MTU discovery",("no","maybe","yes"),"ADVANCED"),numbers("connect-timeout","Connection timeout",0,65535),
    flag("push-peer-info","Push peer information"),
)
VPNC=(
    field("IPSec gateway","Gateway",required=True),field("IPSec ID","Group name",required=True),
    field("Xauth username","Username"),secret("IPSec secret","Group password"),secret("Xauth password","User password"),
    choice("IKE Authmode","Authentication",("psk","hybrid"),"AUTHENTICATION","psk",lockedOnEdit=True,emptyEquivalent="psk"),material("CA-File","CA certificate",when={"IKE Authmode":["hybrid"]},editableExisting=True),
    storage("IPSec secret-flags","Group password storage","IPSec secret",legacyType="ipsec-secret-type"),
    storage("Xauth password-flags","User password storage","Xauth password",legacyType="xauth-password-type"),
    field("Domain","Domain","text","ADVANCED"),choice("Vendor","Vendor",("cisco","netscreen"),"ADVANCED","cisco"),
    field("Application Version","Application version","text","ADVANCED"),
    field("interface-name","Interface name","text","ADVANCED",scope="connection"),
    choice("vpnc-encryption","Encryption",("secure","weak","none"),"ADVANCED","secure",compound="encryption",optionLabels={"secure":"SECURE","weak":"WEAK (SINGLE DES)","none":"NO ENCRYPTION"}),
    
    choice("NAT Traversal Mode","NAT traversal",("natt","none","force-natt","cisco-udp"),"ADVANCED","natt"),
    choice("IKE DH Group","DH group",("dh1","dh2","dh5"),"ADVANCED"),
    choice("Perfect Forward Secrecy","Forward secrecy",("server","nopfs","dh1","dh2","dh5"),"ADVANCED"),
    numbers("Local Port","Local port",0,65535),
    choice("DPD idle timeout (our side)","Dead peer detection",("0",),"ADVANCED",optionLabels={"0":"DISABLED"}),
)
SSH=(
    field("remote","Gateway",required=True),field("remote-ip","Remote IP",required=True),
    field("local-ip","Local IP",required=True),field("netmask","Netmask",required=True),
    flag("ip-6","Use IPv6","CONNECTION"),field("remote-ip-6","Remote IPv6",when={"ip-6":["yes"]}),field("local-ip-6","Local IPv6",when={"ip-6":["yes"]}),
    field("netmask-6","IPv6 netmask",when={"ip-6":["yes"]}),
    choice("auth-type","Authentication",("ssh-agent","password","key"),"AUTHENTICATION","ssh-agent",lockedOnEdit=True),
    storage("password-flags","Password storage","password",options=("0","2"),when={"auth-type":["password"]}),
    secret("password","Password",when={"auth-type":["password"]}),material("key-file","SSH private key",when={"auth-type":["key"]},editableExisting=True),
    numbers("port","Port",1,65535),numbers("tunnel-mtu","Tunnel MTU",1,65535),
    numbers("remote-dev","Remote device number",0,255),flag("tap-dev","Use TAP"),
    field("remote-username","Remote username","text","ADVANCED"),flag("sudo","Use sudo remotely"),
    flag("no-remote-command","No remote command"),field("no-tunnel-interface","No tunnel interface (dummy interface name)","text","ADVANCED"),
    field("socks-bind-address","SOCKS bind address","text","ADVANCED"),
    field("local-bind-address","Local bind address","text","ADVANCED"),
    field("remote-bind-address","Remote bind address","text","ADVANCED"),
    field("sshpass-prompt","Password prompt","text","ADVANCED"),
)
SCHEMAS={"openconnect":OPENCONNECT,"openvpn":OPENVPN,"vpnc":VPNC,"ssh":SSH}

def visible(field,values,defaults):
    return all(values.get(key,defaults.get(key,"")) in options for key,options in field.get("when",{}).items())

def validate(schema,values,editing=False):
    """Validate only admitted exact fields; absent means unchanged on edit."""
    if type(values) is not dict:raise ValueError("INVALID_VALUES")
    specs={f["key"]:f for f in schema}
    if set(values)-set(specs):raise ValueError("UNKNOWN_FIELD")
    if not editing and any(f.get("required") and not values.get(f["key"]) for f in schema):raise ValueError("REQUIRED_FIELD")
    defaults={f["key"]:f["default"] for f in schema}
    for key,value in values.items():
        f=specs[key]
        if f["kind"]=="notice" or (value and not visible(f,values,defaults)):raise ValueError("INACTIVE_FIELD")
        if value and f.get("conditional")=="TOKEN" and values.get("stoken_source",defaults.get("stoken_source")) not in f.get("tokenModes",[]):raise ValueError("INACTIVE_FIELD")
        if value and f["kind"]=="secret":
            keeper=next((x for x in schema if x.get("secretFlag")==key),None)
            if keeper and values.get(keeper["key"]) not in ("0","1"):raise ValueError("SECRET_STORAGE_REQUIRED")
        if type(value) is not str or len(value)>8192 or any(ord(c)<32 or ord(c)==127 for c in value):
            raise ValueError("INVALID_VALUE")
        if editing and (f["kind"]=="secret" or f["kind"]=="path" and not f.get("editableExisting") or f.get("lockedOnEdit")):raise ValueError("CUSTODY_REPLACEMENT_REFUSED")
        if not value:continue
        if f["kind"]=="choice" and value not in f["options"]:raise ValueError("UNKNOWN_OPTION")
        if f["kind"]=="flag" and value not in ("yes","no"):raise ValueError("INVALID_FLAG")
        if f["kind"]=="number" and (not value.isascii() or not value.isdecimal() or not f["minimum"]<=int(value)<=f["maximum"]):raise ValueError("INVALID_NUMBER")
    if values.get("crl-mode") in ("file","directory"):
        key="crl-verify-file" if values["crl-mode"]=="file" else "crl-verify-dir"
        if not values.get(key,defaults.get(key,"")):raise ValueError("REQUIRED_FIELD")
    if values.get("tls-name-mode") in ("subject","name","name-prefix","legacy") and not values.get("tls-name-value",defaults.get("tls-name-value","")):raise ValueError("REQUIRED_FIELD")
    if values.get("proxy-type") in ("http","socks") and not values.get("proxy-server",defaults.get("proxy-server","")):raise ValueError("REQUIRED_FIELD")
    if values.get("ping-exit") and values.get("ping-restart"):raise ValueError("MUTUALLY_EXCLUSIVE")
    if values.get("tls-auth-mode") in ("ta","tls-crypt","tls-crypt-v2") and not values.get(values["tls-auth-mode"],defaults.get(values["tls-auth-mode"],"")):
        raise ValueError("REQUIRED_FIELD")
    if values.get("allow-compression") in ("asym","yes") and not values.get("compression-choice",defaults.get("compression-choice","")):
        raise ValueError("REQUIRED_FIELD")
    return specs
