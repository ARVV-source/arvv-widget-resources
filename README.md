# Terreverte Resources Widget

CPU, RAM, GPU and disk usage in rings, a graph of the last minute, the app using the most RAM and the network speed, for the KDE Plasma 6 desktop. Click it to open System Monitor. It uses the system colors.

- It pauses when a maximized window covers the desktop.
- An NVIDIA GPU is only read while the computer is plugged in: reading it all the time keeps it from powering off and drains the battery. On battery it shows the other GPU.

## Usage

    ./install.sh      # install, or update if you changed something
    ./uninstall.sh    # remove it

To move it or resize it: right-click the desktop → Enter Edit Mode.

The interface is in English, with a Spanish translation. To add a language, copy `po/es.po` to `po/<code>.po` and translate it.

License: GPL-3.0-or-later
