# Wireguard-Auto-Config
*A script to help automate the creation of WireGuard connections*

This is a simple script to help with the process of creating the configuration files for a wireguard connection.  Right now it's in its early phases and doesn't yet actually create the proper configurations.

This code is meant to be used on the device you wish to be your central device.  After a few prompts, it will create the first part of your config file, and then ask for some information to create an SSH connection.
After it is connected to the peer device, it will create the config file on the remote device and then save the public key to be used back on your local device.
Once you have connected all the devices you want to, it will then populate your server's config file with each connection.

IP addresses are automatically created from the first IP address you set, and operate on a 255.255.255.0 subnet mask.

At the moment, this script can only automate the setup, but I hope in the future it will be able to complete the process from start to finish, along with adding some more options.
Happy networking!
