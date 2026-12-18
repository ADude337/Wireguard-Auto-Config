# Wireguard-Auto-Config
*A script to help automate the creation of WireGuard connections*

This script is meant to be run on the device you wish to be your server.

The basic sections of the script are as follow:
- The user is prompted for their root password, and the host device is set up
- The user is prompted to create an SSH connection to a remote device, where the script will automatically create the configuration file based on the information provided in the first section
 - The user repeats the second section as many times as they need, and then the second part of the host configuration file is created

This is still in its early stages, so there are chances for it to break, but it seems to work for basic setup, so I hope it benefits you all.
Happy networking!
