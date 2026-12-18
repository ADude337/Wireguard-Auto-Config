#!/bin/bash
set -eu pipefail

###################################################################################################
##                                        VARIABLE SETUP                                         ##
###################################################################################################

# These first lines set the first two files of your home directory
# The first line pulls the variable SUDO_USER to see who ran the code
#the second part just makes sure it uses the first variable it sees
TARGET_USER="${SUDO_USER:-$USER}"
USER_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)
# config="${USER_HOME}/Projects/wireguardtest.conf"

config="/etc/wireguard/wg0.conf"
installPackages=("wireguard-tools" "openssh" "sshpass")

# these aren't used until later
remoteFile='~/Projects'
i=0
pKeys=()

####################################################################################################
##                     "Before beginning, please make sure you have access to the IP addresses of each device you would like to configure,                       SCRIPT                                              ##
####################################################################################################

printf "Hello, and welcome to the automated wireguard configuration script!\n"
sleep 3
printf "Before beginning, please make sure that any devices you would like to add are turned on and reachable through an SSH connection.\n"
sleep 5
printf "Are you ready to begin? (y|n)\n"
read yn

if [[ "$yn" == "n" ]]; then
  exit 0
fi

# read -s -p "Please enter your sudo password" rPasswd
sudo -v

# setting up the file
echo "Installing needed packages..."
sudo pacman -S --noconfirm "${installPackages[@]}"
# this will need to be uncommented too but it makes testing annoying
sleep 1

# first creates the private key, then uses that to make the public key
echo "Creating public and private keys..."
PRI_KEY=$(wg genkey)
PUB_KEY=$(printf '%s' "${PRI_KEY}" | wg pubkey)
sleep 1

mkdir -p "$(dirname "$config")"
umask 077

echo "Detecing host IP address..."
sleep 1.5
hostIP=$(
  ip -4 route get 1.1.1.1 2>/dev/null |
    awk '{for (i = 1; i <= NF; i++) if ($i == "src") { print $(i + 1); exit }}'
)

if [[ -z "${hostIP:-}" ]]; then
  read -rp "No IP address detected, please enter it here" hostIP </dev/tty
fi

printf "Your IP address has been set to %s, is this correct? (y|n)\n" "$hostIP"
read -r yn

if [[ "$yn" == "n" ]]; then
  echo "Please enter your preferred IP address now:"
  read -r hostIP
fi

# echo "Please provide the current IP address of your device"
# read -r hostIP
echo "Setting things up..."
sleep 2

# takes the last number in an address to streamline client creation
echo "What should be the IP address of this device? (eg. 10.0.0.1)"
read ipaddress
networkNumber="${ipaddress%.*}"
hostNumber="${ipaddress##*.}"
echo "creating config file for this device..."
sleep 1

# this creates the server side of the file
# the %s in this section call the variables after to be used as a string, and simply follow from left to right
#
# also the network made here defaults to a 255.255.255.0 subnet mask just because who needs more than 255 different devices on one network
printf "[Interface]\naddress = %s/24\nListenPort = 51820\nPrivateKey=%s\n\n" "$ipaddress" "$PRI_KEY" | sudo tee "$config" >/dev/null

# this is to steamline the process of testing this script on SSH servers
# this will also be where all the next variables will be stored
# this section does essentially the same thing as the script above,
# but a lot more truncated as much of the setup has already been done.
# the main difference here is that the IP address is autopopulated via going up one for each device added
# to cut down on any mistakes that could be made while inputting IP addresses.
while true; do
  # this will create the wireguard config file on the client computers
  # and then store the keys they make to continue making the config file here
  while true; do
    echo "Please provide the username and the IP address of your remote host (eg. root 10.0.0.1)"
    read -ra clientssh
    if ((${#clientssh[@]} >= 2)); then
      break
    fi

    echo "Please enter both a username and an IP address."
    sleep 1
  done

  read -rsp "Enter sudo password for ${clientssh[0]}@${clientssh[1]}:" remotePass
  echo ""

  if PUB_KEY_C=$(
    SSHPASS="$remotePass" sshpass -e ssh "${clientssh[0]}@${clientssh[1]}" 'bash -s' <<EOF
  printf "Setting up remote device...\n" >&2
  printf '%s\n' "$remotePass" | sudo -S mkdir -p "${config}" >/dev/null 2>&1
  printf '%s\n' "$remotePass" | sudo -S pacman -S --noconfirm wireguard-tools >/dev/null 2>&1
  umask 077
  PRI_KEY_C=\$(wg genkey)
  PUB_KEY_C=\$(printf '%s' "\$PRI_KEY_C" | wg pubkey)
  printf '%s\n' "$remotePass" | printf "[Interface]\nAddress = %s.%s/24\nPrivateKey = %s\n\n" "$networkNumber" "$((hostNumber + i + 1))" "\$PRI_KEY_C" | sudo -S tee ${config} >/dev/null
  printf '%s\n' "$remotePass" | printf "[Peer]\nPublicKey = %s\nEndpoint = %s:51820\nAllowedIPs = %s.0/24\nPersistentKeepalive = 25\n" "$PUB_KEY" "$hostIP" "$networkNumber" | sudo -S tee -a ${config} >/dev/null
  printf '%s' "\$PUB_KEY_C"
EOF
  ) && [[ -n "$PUB_KEY_C" ]]; then
    ((++i)) || true
    unset remotePass
    pKeys+=("$PUB_KEY_C")
    echo "Remote setup complete!"
    sleep 2
  else
    echo "Device setup failed :(" >&2
  fi
  echo "Would you like to add another device? (y|n)"
  read yn
  if [[ "$yn" == "n" ]]; then
    break
  fi
done

i=0

# this makes a separate peer config file for each client created in the last step
for key in ${pKeys[@]}; do
  ((++i))
  printf "[Peer]\nPublicKey = %s\nAllowedIPs = %s.%s/32\n" "$key" "$networkNumber" "$((hostNumber + i))" | sudo tee -a "$config" >/dev/null
done

echo "Adding new clients to your config file..."
sleep 2

echo "Your config files should now be all set up."
echo "You can run 'sudo wg-quick up wg0' to start your new wireguard connections."
echo "Happy networking!"
