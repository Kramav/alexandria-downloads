# The wall and login on another screen size.
start_all()
login_ready()
machine.screenshot("login")
machine.send_chars("tokyo3\n")
desktop_ready()
machine.screenshot("wall")
