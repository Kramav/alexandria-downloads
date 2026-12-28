# SEELE for NixOS

> **Takeaway:** the command `seele` tells you **what happened on this computer since you last asked**: crashes, failed services, disks that fill up, new things that start by themselves, and your own updates. It also keeps appointments. Beside the NERV desktop it is a staged **call on your screen**, with stone slabs that speak; as text it works on every NixOS desktop.

![The call](pictures/call.png)

> **Tested in virtual machines** with NixOS **26.11**. Real hardware is still untested.

> **You use NERV?** The NERV download already holds this folder: `~/nerv-nixos/seele/seele`. After the install, `nerv-update` keeps it new.

## Start

1. Download, as your normal user, from any folder. This makes the folder `~/seele`; `~` is your home folder:

   ```bash
   curl -L https://github.com/Kramav/alexandria-downloads/releases/download/seele/seele.tar.gz | tar xz -C ~
   ```

2. Check it. You must see `GUIDE.md`, `README.md`, `pictures`, `seele` and `verification-log.md`:

   ```bash
   ls ~/seele
   ```

3. Follow [the guide](GUIDE.md) from section 3, step 2. It takes about five minutes.

[Test results](verification-log.md)
