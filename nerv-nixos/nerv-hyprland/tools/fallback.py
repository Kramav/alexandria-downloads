# A broken login screen must still give a login. F3 must give the text login too.
start_all()
machine.wait_for_unit("greetd.service")
machine.wait_until_succeeds("pgrep -f '[t]uigreet'", timeout=60)
machine.sleep(3)
machine.screenshot("fallback-text-login")
machine.send_chars("alice\n"); machine.sleep(2)
machine.send_chars("tokyo3\n")
desktop_ready()
