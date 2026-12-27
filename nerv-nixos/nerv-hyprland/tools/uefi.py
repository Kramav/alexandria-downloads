# The boot menu on a UEFI computer. The first start comes from the test disk itself, so the menu shows at once.
start_all()
for i in range(14):
    time.sleep(1)
    machine.screenshot(f"menu-{i:02}")
machine.wait_for_unit("greetd.service", timeout=90)
machine.succeed("test -d /sys/firmware/efi")
print(machine.succeed("ls -R /boot/EFI | head -20; grep -c theme.txt /boot/grub/grub.cfg"))
