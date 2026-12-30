# Power menu and hibernation

`SUPER+ESCAPE` runs its tiles through `scripts/session-action.sh`. That asks
logind whether the machine can do it, runs the action, and sends a notification
naming the error when it cannot or did not. A tile this machine cannot use is
dimmed. The tiles themselves are in `quickshell/settings.json`.

## Making hibernate work

Hibernate writes RAM to disk, so it needs disk-backed swap and an initramfs that
reads it back. zram lives in RAM and does not count. Until both exist logind
answers `na` and the tile stays dimmed. On Arch with UEFI and a plain ext4 root,
[linux-setup](https://github.com/bpatel1121/linux-setup) does it all, then reboot
and check it as below:

```
~/Projects/linux-setup/setup.sh --hibernate
```

By hand, with the `udev` hook in mkinitcpio, the same steps are:

Keep zram, it has the higher priority and stays the everyday swap. Add a swap
file as large as RAM (32G here):

```
sudo mkswap -U clear --size 32G --file /swapfile
echo '/swapfile none swap defaults 0 0' | sudo tee -a /etc/fstab
sudo systemctl daemon-reload
sudo swapon /swapfile
```

In `/etc/mkinitcpio.conf` add `resume` to `HOOKS`, after `block` and before
`filesystems`:

```
HOOKS=(... block resume filesystems fsck)
```

On UEFI that is all: systemd records the swap file and its offset in the
`HibernateLocation` EFI variable, and the hook reads it from there. Without UEFI
the kernel command line (`/etc/kernel/cmdline`) also needs both by hand:

```
resume=UUID=<findmnt -no UUID -T /swapfile>
resume_offset=<first physical_offset from: sudo filefrag -v /swapfile>
```

Rebuild every boot image and reboot:

```
sudo mkinitcpio -P
```

Then check it, with work saved:

```
busctl call org.freedesktop.login1 /org/freedesktop/login1 \
    org.freedesktop.login1.Manager CanHibernate      # s "yes"
systemctl hibernate
```

The machine must power off completely, and come back to the same session behind
the lock screen.

---

[← docs index](README.md) · [repo root](../README.md)
