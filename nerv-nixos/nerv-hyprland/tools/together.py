# nerv.nix beside kali.nix: login, both test scripts, and one tool in a terminal.
start_all()
sign_in()
with subtest("the desktop test script passes beside kali.nix"):
    status, out = machine.execute(user("bash /etc/test-desktop.sh"), timeout=120)
    print(out)
    assert status == 0, "test-desktop.sh failed"
with subtest("the Kali parts work beside the desktop"):
    print(machine.succeed(user("nmap --version")))
    status, out = machine.execute(user("bash /etc/test-system.sh"), timeout=300)
    print(out)
    # Only the group top10 is installed. Checks for other groups must fail here, and nothing else.
    failed = {line[6:].strip() for line in out.splitlines() if line.startswith("FAIL")}
    other_groups = {
        "tools from every group are installed", "hashcat cracks a known hash", "mimikatz and web shells are in place",
        "trufflehog finds a planted key", "mat2 removes hidden data from a file",
    }
    assert failed == other_groups, f"unexpected: {failed ^ other_groups}"
with subtest("the first terminal gives a prompt, not the Z Shell questionnaire"):
    seen = machine.execute(user("script -qec 'timeout 5 zsh -i' /dev/null < /dev/null"))[1]
    assert "Z Shell configuration function" not in seen, seen
with subtest("a tool runs in a terminal on the desktop"):
    machine.succeed(user("systemd-run --user kitty --hold nmap -Pn -sT -p 22,80 127.0.0.1"))
    machine.sleep(10)
    machine.screenshot("together")
