#!/bin/sh
set -eu

# Flannel already routes the pod CIDR through eth0. Allow the WebUI ports
# across nodes in addition to the local subnet that Hotio allows.
nft add rule inet hotio input iifname eth0 ip saddr "$CLUSTER_POD_CIDR" tcp dport '{ 8080, 7476 }' counter accept
nft add rule inet hotio output oifname eth0 ip daddr "$CLUSTER_POD_CIDR" tcp sport '{ 8080, 7476 }' ct state established counter accept

# Leave qui's Kubernetes DNS and OIDC requests on the cluster network.
dns_address=$(awk '$1 == "nameserver" { print $2; exit }' /network/qui-resolv.conf)
lan_gateway=$(ip -4 -j route get "$INGRESS_ADDRESS" | jq -er '.[0] | select(.dev == "eth0") | .gateway')
ip -4 route replace "$dns_address/32" via "$lan_gateway" dev eth0

nft add rule inet hotio output oifname eth0 ip daddr "$dns_address" udp dport 53 counter accept
nft add rule inet hotio output oifname eth0 ip daddr "$dns_address" tcp dport 53 counter accept
nft add rule inet hotio input iifname eth0 ip saddr "$dns_address" ct state established counter accept
nft add rule inet hotio output oifname eth0 ip daddr "$INGRESS_ADDRESS" tcp dport 443 counter accept
nft add rule inet hotio input iifname eth0 ip saddr "$INGRESS_ADDRESS" tcp sport 443 ct state established counter accept
