# Boot menu, start-up picture and disk password.
start_all()
machine.wait_for_unit("greetd.service", timeout=90)
with subtest("prepare an encrypted disk and make it the next system"):
    machine.succeed("echo -n magi | cryptsetup luksFormat -q --iter-time=1 /dev/vdb -")
    machine.succeed("echo -n magi | cryptsetup luksOpen /dev/vdb new - && mkfs.ext4 -q /dev/mapper/new && cryptsetup close new")
    machine.succeed("/run/current-system/specialisation/locked-disk/bin/switch-to-configuration boot")
    print(machine.succeed("grep -E '^ *(menuentry|submenu)|theme|loadfont' /boot/grub/grub.cfg"))
    machine.succeed("[ $(grep -c '^ *menuentry' /boot/grub/grub.cfg) -ge 2 ]")
    machine.succeed("sync")
machine.shutdown()
machine.start()
with subtest("the menu is drawn, and the start-up picture asks for the password"):
    for i in range(26):
        time.sleep(1)
        machine.screenshot(f"boot-{i:02}")
    # A busy computer shows the field later: type again when the disk did not open.
    for attempt in range(3):
        machine.send_chars("mag"); time.sleep(1); machine.screenshot("boot-password")
        machine.send_chars("i\n")
        try:
            machine.wait_for_console_text(r"EXT4-fs \(dm-", timeout=15)
            break
        except Exception:
            print("The disk is not open yet")
    for i in range(6):
        machine.screenshot(f"start-{i}")
        time.sleep(0.7)
with subtest("the right disk password starts the system"):
    machine.wait_for_unit("greetd.service", timeout=60)
    assert "/dev/mapper/cryptroot on / " in machine.succeed("mount")
going_down("poweroff")
