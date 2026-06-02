package io.nekohasekai.sfa.custom

object Config {
    val EMBEDDED_CONFIG = """
{
  "log": { "level": "info" },
  "dns": {
    "servers": [
      { "tag": "dns-remote", "address": "https://1.1.1.1/dns-query", "detour": "proxy" },
      { "tag": "dns-local", "address": "223.5.5.5", "detour": "direct" }
    ],
    "rules": [
      { "outbound": "any", "server": "dns-local" },
      { "geosite": "cn", "server": "dns-local" }
    ],
    "strategy": "prefer_ipv4"
  },
  "inbounds": [
    { "type": "tun", "tag": "tun-in", "interface_name": "tun0", "inet4_address": "172.19.0.1/30", "auto_route": true, "strict_route": true, "sniff": true }
  ],
  "outbounds": [
    {
      "type": "hysteria2", "tag": "proxy",
      "server": "43.160.209.24", "server_port": 8443,
      "password": "61782b88c5dcf69182e32254f7684368",
      "obfs": { "type": "salamander", "password": "quant2024-hysteria-obfs" },
      "tls": { "enabled": true, "insecure": true }
    },
    { "type": "direct", "tag": "direct" },
    { "type": "dns", "tag": "dns-out" },
    { "type": "block", "tag": "block" }
  ],
  "route": {
    "rules": [
      { "protocol": "dns", "outbound": "dns-out" },
      { "geosite": "category-ads-all", "outbound": "block" },
      { "geosite": "cn", "geoip": "cn", "outbound": "direct" },
      { "geosite": "google", "outbound": "proxy" }
    ],
    "auto_detect_interface": true,
    "final": "proxy"
  }
}
""".trimIndent()
}
