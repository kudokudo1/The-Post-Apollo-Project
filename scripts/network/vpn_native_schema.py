"""Finite native provider fields. Values are the actual NM VPN data keys,
not display names or shell arguments. Provider validates the final candidate."""
def field(key,label,kind="text",group="CONNECTION",options=(),default="",**kw):
    return dict(key=key,label=label,kind=kind,group=group,options=list(options),default=default,**kw)
def choice(key,label,options,group="CONNECTION",default="",**kw):
    return field(key,label,"choice",group,options,default,**kw)
def flag(key,label,group="ADVANCED"):
    return field(key,label,"flag",group,default="no")
def material(key,label,group="CERTIFICATES",**kw):
    return field(key,label,"path",group,**kw)
def secret(key,label,group="AUTHENTICATION",**kw):
    return field(key,label,"secret",group,**kw)
def numbers(key,label,minimum,maximum,group="ADVANCED"):
    return field(key,label,"number",group,minimum=minimum,maximum=maximum)

OPENCONNECT=(
    field("gateway","Gateway",required=True),
    field("proxy","HTTP / SOCKS proxy"),
    field("useragent","User agent","text","ADVANCED"),
    field("reported_os","Reported OS","text","ADVANCED"),
    material("cacert","CA certificate"),
    material("usercert","User certificate"),
    material("userkey","Private key"),
    material("mcacert","Machine certificate",conditional="MCA"),
    material("mcakey","Machine private key",conditional="MCA"),
    flag("pem_passphrase_fsid","Derive passphrase from filesystem ID"),
    flag("prevent_invalid_cert","Prevent accepting invalid certificates"),
    flag("disable_udp","Disable UDP"),
    choice("stoken_source","Token mode",(),"AUTHENTICATION",default="disabled"),
    secret("stoken_string","Token secret",conditional="TOKEN"),
)
OPENVPN=(
    field("remote","Gateway",required=True),
    choice("connection-type","Authentication",("tls","password","password-tls","static-key"),"AUTHENTICATION","tls"),
    field("username","Username","text","AUTHENTICATION"),
    secret("password","Password"),secret("cert-pass","Private key password"),
    material("ca","CA certificate"),material("cert","User certificate"),material("key","Private key"),
    material("static-key","Static key"),
    choice("static-key-direction","Static key direction",("0","1"),"CERTIFICATES"),
    field("remote-ip","Remote IP"),field("local-ip","Local IP"),
    numbers("port","Port",1,65535),numbers("reneg-seconds","Renegotiation seconds",0,604800),
    choice("compress","Compression",("lzo","lz4","lz4-v2","stub","stub-v2"),"ADVANCED"),
    flag("proto-tcp","Use TCP"),field("dev","Device name","text","ADVANCED"),
    choice("dev-type","Device type",("tun","tap"),"ADVANCED"),
    numbers("tunnel-mtu","Tunnel MTU",68,65535),numbers("fragment-size","Fragment size",1,65535),
    flag("mssfix","Restrict TCP MSS"),
    flag("remote-random","Randomize remote hosts"),flag("remote-random-hostname","Randomize hostname"),
    flag("tun-ipv6","IPv6 tunnel"),flag("float","Accept changed peer address"),
    numbers("ping","Ping seconds",1,86400),numbers("ping-exit","Ping exit seconds",1,86400),
    numbers("ping-restart","Ping restart seconds",1,86400),numbers("max-routes","Maximum routes",1,65535),
    field("cipher","Cipher","text","SECURITY"),field("auth","HMAC authentication","text","SECURITY"),
    field("data-ciphers","Data ciphers","text","SECURITY"),
    field("data-ciphers-fallback","Fallback data cipher","text","SECURITY"),
    material("crl-verify-file","CRL file","SECURITY"),
    field("tls-remote","TLS remote name","text","SECURITY"),
    field("verify-x509-name","Verify X.509 name","text","SECURITY"),
    choice("remote-cert-tls","Remote certificate role",("server","client"),"SECURITY"),
    choice("ns-cert-type","Netscape certificate role",("server","client"),"SECURITY"),
    material("ta","TLS authentication key","SECURITY"),choice("ta-dir","TLS key direction",("0","1"),"SECURITY"),
    material("tls-crypt","TLS crypt key","SECURITY"),material("tls-crypt-v2","TLS crypt v2 key","SECURITY"),
    material("extra-certs","Extra certificates","SECURITY"),
    field("tls-cipher","TLS cipher","text","SECURITY"),
    choice("tls-version-min","Minimum TLS version",("1.0","1.1","1.2","1.3"),"SECURITY"),
    choice("tls-version-max","Maximum TLS version",("1.0","1.1","1.2","1.3"),"SECURITY"),
    choice("proxy-type","Proxy type",("http","socks"),"PROXY"),field("proxy-server","Proxy server","text","PROXY"),
    numbers("proxy-port","Proxy port",1,65535,"PROXY"),flag("proxy-retry","Retry proxy","PROXY"),
    field("http-proxy-username","Proxy username","text","PROXY"),secret("http-proxy-password","Proxy password","PROXY"),
    choice("mtu-disc","MTU discovery",("no","maybe","yes"),"ADVANCED"),numbers("connect-timeout","Connection timeout",1,86400),
    flag("push-peer-info","Push peer information"),
)
VPNC=(
    field("IPSec gateway","Gateway",required=True),field("IPSec ID","Group name",required=True),
    field("Xauth username","Username"),secret("IPSec secret","Group password"),secret("Xauth password","User password"),
    choice("IKE Authmode","Authentication",("psk","hybrid"),"AUTHENTICATION","psk"),material("CA-File","CA certificate"),
    field("Domain","Domain","text","ADVANCED"),choice("Vendor","Vendor",("cisco","netscreen"),"ADVANCED","cisco"),
    field("Application Version","Application version","text","ADVANCED"),
    
    choice("NAT Traversal Mode","NAT traversal",("natt","none","force-natt","cisco-udp"),"ADVANCED","natt"),
    choice("IKE DH Group","DH group",("dh1","dh2","dh5"),"ADVANCED"),
    choice("Perfect Forward Secrecy","Forward secrecy",("server","nopfs","dh1","dh2","dh5"),"ADVANCED"),
    numbers("Local Port","Local port",0,65535),numbers("DPD idle timeout (our side)","Dead peer timeout",0,86400),
)
SSH=(
    field("remote","Gateway",required=True),field("remote-ip","Remote IP",required=True),
    field("local-ip","Local IP",required=True),field("netmask","Netmask",required=True),
    flag("ip-6","Use IPv6","CONNECTION"),field("remote-ip-6","Remote IPv6"),field("local-ip-6","Local IPv6"),
    field("netmask-6","IPv6 netmask"),
    choice("auth-type","Authentication",("ssh-agent","password","key"),"AUTHENTICATION","ssh-agent"),
    secret("password","Password"),material("key-file","SSH private key"),
    numbers("port","Port",1,65535),numbers("tunnel-mtu","Tunnel MTU",68,65535),
    field("remote-dev","Remote device","text","ADVANCED"),flag("tap-dev","Use TAP"),
    field("remote-username","Remote username","text","ADVANCED"),flag("sudo","Use sudo remotely"),
    flag("no-remote-command","No remote command"),flag("no-tunnel-interface","No tunnel interface"),
    field("socks-bind-address","SOCKS bind address","text","ADVANCED"),
    field("local-bind-address","Local bind address","text","ADVANCED"),
    field("remote-bind-address","Remote bind address","text","ADVANCED"),
    field("sshpass-prompt","Password prompt","text","ADVANCED"),
)
SCHEMAS={"openconnect":OPENCONNECT,"openvpn":OPENVPN,"vpnc":VPNC,"ssh":SSH}

def validate(schema,values,editing=False):
    """Validate only admitted exact fields; absent means unchanged on edit."""
    if type(values) is not dict:raise ValueError("INVALID_VALUES")
    specs={f["key"]:f for f in schema}
    if set(values)-set(specs):raise ValueError("UNKNOWN_FIELD")
    if not editing and any(f.get("required") and not values.get(f["key"]) for f in schema):raise ValueError("REQUIRED_FIELD")
    for key,value in values.items():
        f=specs[key]
        if type(value) is not str or len(value)>8192 or any(ord(c)<32 or ord(c)==127 for c in value):
            raise ValueError("INVALID_VALUE")
        if editing and f["kind"] in ("secret","path"):raise ValueError("CUSTODY_REPLACEMENT_REFUSED")
        if not value:continue
        if f["kind"]=="choice" and value not in f["options"]:raise ValueError("UNKNOWN_OPTION")
        if f["kind"]=="flag" and value not in ("yes","no"):raise ValueError("INVALID_FLAG")
        if f["kind"]=="number" and (not value.isascii() or not value.isdecimal() or not f["minimum"]<=int(value)<=f["maximum"]):raise ValueError("INVALID_NUMBER")
    return specs
