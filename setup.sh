#!/bin/bash
set -euo pipefail

# These first lines set the first two files of your home directory
# The first line pulls the variable SUDO_USER to see who ran the code
#the second part just makes sure it uses the first variable it sees
TARGET_USER="${SUDO_USER:-$USER}"
USER_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)
config="${USER_HOME}/Projects/wasgood/wireguardtest.conf"

echo "Hello, and welcome to the automated wireguard configuration script!"
echo "Before beginning, please make sure you have access to the IP addresses of each device you would like to configure, as well as any required things for a secure shell (SSH) connection"
echo "Are you ready to begin? (y|n)"
read yn

if [[ "$yn" == "n" ]]; then
  exit 0
fi

# setting up the file
echo "installing needed packages..."
# pacman -S --noconfirm wireguard-tools openssh
# this will need to be uncommented too but it makes testing annoying

# first creates the private key, then uses that to make the public key
echo "creating public and private keys..."
PRI_KEY=$(wg genkey)
PUB_KEY=$(printf '%s' "${PRI_KEY}" | wg pubkey)

echo "creating config file for this device..."
mkdir -p "$(dirname "$config")"
umask 077

# takes the last number in an address to streamline client creation
echo "What should be the IP address of this device? (eg. 10.0.0.1)"
read ipaddress
networkNumber="${ipaddress%.*}"
hostNumber="${ipaddress##*.}"

# this creates the server side of the file
# the %s in this section call the variables after to be used as a string, and simply follow from left to right
#
# also the network made here defaults to a 255.255.255.0 subnet mask just because who needs more than 255 different devices on one network
printf "[Interface]\naddress = %s/24\nListenPort = 51820\nPrivateKey=%s\n" "$ipaddress" "$PRI_KEY" >"$config"
echo " " >>"$config"

# this is to steamline the process of testing this script on SSH servers
# this will also be where all the next variables will be stored
remoteFile='~/Projects'
i=0
pKeys=()

echo "Please provide the current IP address of your device (NOT the one you set above)"
read -r hostIP

# this section does essentially the same thing as the script above,
# but a lot more truncated as much of the setup has already been done.
# the main difference here is that the IP address is autopopulated via going up one for each device added
# to cut down on any mistakes that could be made while inputting IP addresses.
while true; do
  # this will create the wireguard config file on the client computers
  # and then store the keys they make to continue making the config file here
  echo "Please provide the username and the IP address of the first host (eg. root 10.0.0.1)"
  read -ra clientssh

  read -rsp "Enter sudo password for ${clientssh[0]}@${clientssh[1]}: " remotePass
  echo ""

  ((++i))
  PUB_KEY_C=$(ssh "${clientssh[0]}@${clientssh[1]}" 'bash -s' <<EOF
    mkdir -p ${remoteFile} >&2
    printf '%s\n' "$remotePass" | sudo -S pacman -S --noconfirm wireguard-tools >&2    
    umask 077
    PRI_KEY_C=\$(wg genkey)
    PUB_KEY_C=\$(printf '%s' "\$PRI_KEY_C" | wg pubkey)
    printf "[Interface]\naddress = %s.%s/24\nPrivateKey = %s\n\n" "$networkNumber" "$((hostNumber + i))" "\$PRI_KEY_C" > ${remoteFile}/wireguardtest.conf
    printf "[Peer]\nPublicKey = %s\nEndpoint = %s:51820\nAllowedIPs = %s.0/24\nPersistentKeepalive = 25\n" "$PUB_KEY" "$hostIP" "$networkNumber" >> ${remoteFile}/wireguardtest.conf
    printf '%s' "\$PUB_KEY_C"
EOF
  )
  unset remotePass
  pKeys+=("$PUB_KEY_C")
  echo "would you like to add another device? (y|n)"
  read yn
  if [[ "$yn" == "n" ]]; then
    break
  fi
done

echo "Adding new clients to your config file..."
i=0

# this makes a separate peer config file for each client created in the last step
for key in ${pKeys[@]}; do
  ((++i))
  printf "[Peer]\nPublicKey = %s\nAllowedIPs = %s.%s/32\n" "$key" "$networkNumber" "$((hostNumber + i))" >>"$config"
done

printf "Your config files should now be all set up.\nHappy networking!"
