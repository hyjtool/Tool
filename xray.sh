#!/usr/bin/env bash
set -euo pipefail

echo "=========================================="
echo "                                         Xray Installer                                               "
echo "=========================================="

read -r -p "1. 请输入监听端口 (默认 443): " port
read -r -s -p "2. 请输入密码 : " password
echo ""
read -r -p "3. 请输入 VLESS UUID : " uuid
read -r -p "4. 请输入 Reality 目标域名/SNI : " reality_dest
read -r -p "5. 请输入 Reality privateKey: " reality_private_key
read -r -p "6. 请输入证书路径 (默认 /etc/ssl/xray/cert.crt): " cert_file
read -r -p "7. 请输入私钥路径 (默认 /etc/ssl/xray/key.key): " key_file

port=${port:-443}
uuid=${uuid:-ddce2e1e-2f85-4023-a7cb-d0972c388a87}
reality_dest=${reality_dest:-abc.cc}
cert_file=${cert_file:-/etc/ssl/xray/cert.crt}
key_file=${key_file:-/etc/ssl/xray/key.key}

if [[ -z "$reality_private_key" ]]; then
    echo "错误：Reality privateKey 不能为空（可用 xray x25519 生成）。"
    exit 1
fi

if [[ ! -f "$cert_file" || ! -f "$key_file" ]]; then
    echo "错误：找不到证书或私钥文件，请检查路径。"
    exit 1
fi

if command -v apt-get >/dev/null 2>&1; then
    apt-get update && apt-get install -y curl
elif command -v dnf >/dev/null 2>&1; then
    dnf install -y curl
elif command -v yum >/dev/null 2>&1; then
    yum install -y curl
elif command -v zypper >/dev/null 2>&1; then
    zypper install -y curl
fi

bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install

cert_dir=$(dirname "$cert_file")
key_dir=$(dirname "$key_file")

chmod o+x / /etc /etc/ssl "$cert_dir" "$key_dir" 2>/dev/null || true
chown root:xray "$cert_file" "$key_file"
chmod 0644 "$cert_file"
chmod 0640 "$key_file"

cat > /usr/local/etc/xray/config.json <<EOF
{
    "log": {
        "loglevel": "warning"
    },
    "inbounds": [
        {
            "port": ${port},
            "protocol": "trojan",
            "settings": {
                "clients": [
                    {
                        "password": "${password}",
                        "email": "love@example.com"
                    }
                ]
            },
            "streamSettings": {
                "network": "tcp",
                "security": "tls",
                "tlsSettings": {
                    "alpn": [
                        "http/1.1"
                    ],
                    "certificates": [
                        {
                            "certificateFile": "${cert_file}",
                            "keyFile": "${key_file}"
                        }
                    ]
                }
            }
        },
        {
            "port": ${port},
            "protocol": "vless",
            "settings": {
                "clients": [
                    {
                        "id": "${uuid}",
                        "flow": "xtls-rprx-vision"
                    }
                ],
                "decryption": "none"
            },
            "streamSettings": {
                "network": "raw",
                "security": "reality",
                "realitySettings": {
                    "target": "${reality_dest}:443",
                    "serverNames": [
                        "${reality_dest}"
                    ],
                    "privateKey": "${reality_private_key}",
                    "shortIds": [
                        "",
                        "0123456789abcdef"
                    ]
                }
            }
        },
        {
            "tag": "hy2-in",
            "listen": "0.0.0.0",
            "port": ${port},
            "protocol": "hysteria",
            "settings": {
                "version": 2,
                "clients": [
                    {
                        "auth": "${password}",
                        "email": "user@xray.com"
                    }
                ]
            },
            "streamSettings": {
                "network": "hysteria",
                "security": "tls",
                "tlsSettings": {
                    "serverName": "520520",
                    "alpn": [
                        "h3"
                    ],
                    "certificates": [
                        {
                            "certificateFile": "${cert_file}",
                            "keyFile": "${key_file}"
                        }
                    ]
                },
                "hysteriaSettings": {
                    "version": 2
                }
            }
        }
    ],
    "outbounds": [
        {
            "protocol": "freedom"
        }
    ]
}
EOF

chown root:xray /usr/local/etc/xray/config.json
chmod 0640 /usr/local/etc/xray/config.json

systemctl enable --now xray

systemctl status --no-pager xray