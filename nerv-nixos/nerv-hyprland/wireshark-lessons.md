# Wireshark in 12 short lessons

> **Takeaway:** you need no list of commands. Every filter is one sentence with three blocks: **what, is, value** (`ip.addr == 192.168.1.31`). Learn to say that sentence, and look up the first block when you need it.

> **Scope.** The written copy of the lessons in the window Listen of the NERV desktop ([README.md](README.md) §9.14). You can also do them in any Wireshark 4 on any system: open the practice record [practice.pcap](nerv/apps/listen/practice.pcap) with **File, Open**.

> **Sourcing note (2026-12-30).** Made by [tools/lessons.py](tools/lessons.py) from the file that the window uses. Each answer with a filter, and each command in the list at the end, was run with `tshark` 4.6 on the practice record. The record is made by [tools/practice.py](tools/practice.py): invented computers, no traffic of a real person.

> **Warning:** listen only in a network that is yours, or with permission in writing.

## Contents

1. [What a packet is](#lesson-1-what-a-packet-is)
2. [Start and stop](#lesson-2-start-and-stop)
3. [The four parts of the window](#lesson-3-the-four-parts-of-the-window)
4. [One sentence, three blocks](#lesson-4-one-sentence-three-blocks)
5. [Names: DNS](#lesson-5-names-dns)
6. [The greeting: TCP](#lesson-6-the-greeting-tcp)
7. [Follow one talk](#lesson-7-follow-one-talk)
8. [Locked or open: TLS and HTTP](#lesson-8-locked-or-open-tls-and-http)
9. [Why is it slow?](#lesson-9-why-is-it-slow)
10. [Who talks most?](#lesson-10-who-talks-most)
11. [See your own nmap scan](#lesson-11-see-your-own-nmap-scan)
12. [Save, share, delete](#lesson-12-save-share-delete)
13. [All 40 commands, by what you want to know](#all-commands)
14. [Answers](#answers)

## Lesson 1: What a packet is

**A computer never sends a whole page. It cuts everything into small packets.** It is like a long letter on many postcards. Each card says from whom, to whom, and carries a small piece.

| Who | What it says              | In Wireshark |
|-----|---------------------------|--------------|
| you | card 1: Dear friend, how  | 99 B         |
| you | card 2: are you? I wanted | 99 B         |
| you | card 3: to tell you ...   | 83 B         |

**Your turn:** How many packets are in the practice record?

**Tip:** In Wireshark, the number stands at the bottom right.

## Lesson 2: Start and stop

**To listen, you choose a place: Wi-Fi, cable, or this computer only. Then you start, do one thing, and stop.** Do not record a whole day. Press record, sing the song, press stop.

- Close programs that you do not need. Each one talks.
- Start. Do the one thing that you ask about, for example open one page.
- Stop. A short record is a readable record.
- In Wireshark: a double click on wlan0 starts, the red square stops.

## Lesson 3: The four parts of the window

**Wireshark shows a sieve, a list, envelopes and raw bytes. Three of them show the same packet.** A pile of letters: you sort them, choose one, open its envelopes, and hold the paper to the light.

1. **The sieve** (top line): what you want to see. Green: understood. Red: a typing error.
2. **The list:** one line for each packet: when, from, to, what kind.
3. **The envelopes:** the packet that you clicked, from the outer envelope to the letter.
4. **The raw bytes:** the same as numbers. You rarely need it.

**Your turn:** Type this into the sieve: tls.handshake.type == 1

**Tip:** It shows the first letter of each locked talk. That letter names the site.

## Lesson 4: One sentence, three blocks

**You need no list of commands. Every filter is one sentence: what, is, value.** Partner is printer. Door is 443. Size is more than 1000. The words change, the sentence stays.

| `ip.addr` | `==` | `192.168.1.1` |
|-----------|------|---------------|
| partner   | is   | the router    |

**Your turn:** Show only the packets to or from the printer, 192.168.1.31.

**Tip:** Take the sentence above and change the value.

## Lesson 5: Names: DNS

**Computers find each other by number. Before a page opens, your computer asks for the number of the name.** You look up a friend in the address book before you call.

| Who  | What it says                        | In Wireshark |
|------|-------------------------------------|--------------|
| you  | What is the address of example.org? | DNS          |
| they | example.org is at 198.51.100.7.     | DNS          |

**Your turn:** Show all questions and answers about names.

**Tip:** Often one word is enough: the short name of the kind of talk.

## Lesson 6: The greeting: TCP

**Before two computers talk, they greet in three steps.** It is like a phone call: Hello? Hello, can you hear me? Yes.

| Who  | What it says          | In Wireshark |
|------|-----------------------|--------------|
| you  | Can we talk?          | SYN          |
| they | Yes. Can you hear me? | SYN, ACK     |
| you  | Yes.                  | ACK          |

**Your turn:** Show only the first step of each greeting.

**Tip:** tcp.flags.syn == 1 shows the first and the second step. The second one also carries ACK. Leave it out with && and a second sentence.

## Lesson 7: Follow one talk

**A page is many packets. Follow puts them together again, so that you read one text.** You lay the postcards in order and read the letter.

| Who | What it says                 | In Wireshark |
|-----|------------------------------|--------------|
| you | Here is something for /login | POST         |
| you | name=shinji&password= ?      | the form     |

- In this window: choose a packet and press F.
- In Wireshark: right click on a packet, Follow, TCP Stream.

**Your turn:** Someone logged in to example.org without a lock. What is the password?

**Tip:** Find the talk with example.org. Then: right click, Follow, TCP Stream.

## Lesson 8: Locked or open: TLS and HTTP

**With a lock, others see who you talk to and how much. Without a lock, they can read all of it.** A letter in an envelope, and a postcard.

| Who  | What it says                                   | In Wireshark |
|------|------------------------------------------------|--------------|
| you  | I want video.example.net. These locks I know.  | Client Hello |
| they | We take this lock. Here is my half of the key. | Server Hello |
| you  | locked                                         | App. Data    |

**Your turn:** Show only the packets that belong to a lock.

**Tip:** The lock of the web is called TLS.

## Lesson 9: Why is it slow?

**Slow has three common reasons: a packet was lost, the name took long, or the other side needs time.** The mail lost a card, you searched in the address book, or your friend thinks before the answer.

| Who  | What it says                               | In Wireshark   |
|------|--------------------------------------------|----------------|
| they | piece 3 of the page                        | lost           |
| you  | I still wait for the one before.           | Dup ACK        |
| they | I send this again. The first one was lost. | Retransmission |

**Your turn:** Show only the packets that had to be sent again.

**Tip:** Wireshark keeps its own notes under tcp.analysis. The word for sending again is retransmission.

## Lesson 10: Who talks most?

**Do not count packets yourself. Ask for the list of partners.** You look at the phone bill, not at each call.

- In this window: the first question, Who does this computer talk to?
- In Wireshark: Statistics, Conversations, then a click on Bytes.

**Your turn:** Who sent and got the most bytes in the practice record?

**Tip:** In Wireshark: Statistics, Conversations.

## Lesson 11: See your own nmap scan

**A scan asks many doors, one after the other: can we talk? A closed door says no. An open one says yes.** Someone walks down a corridor and knocks at each door.

| Who  | What it says             | In Wireshark |
|------|--------------------------|--------------|
| you  | Can we talk? (door 23)   | SYN          |
| they | No. This door is closed. | RST, ACK     |
| you  | Can we talk? (door 22)   | SYN          |
| they | Yes. Can you hear me?    | SYN, ACK     |

**Your turn:** How many doors were open on 192.168.1.20?

**Tip:** An open door answers with SYN and ACK. Try: ip.src == 192.168.1.20 && tcp.flags.syn == 1

## Lesson 12: Save, share, delete

**A record can hold passwords, names and places. Treat it like a diary.** You would not post your diary to ask a question about one page.

- In this window: S saves it in the folder Captures in your home folder. Without S, nothing stays.
- Share only what is needed: in Wireshark, set a filter, then File, Export Specified Packets.
- Delete old records. Each one stays readable for ever.
- Record only your own traffic, or with permission in writing.

## All commands

The 40 commands of the window, with plain names. Type one into the sieve.

- **A packet had to be sent again:** `tcp.analysis.retransmission` The first one was lost on the way.
- **An answer took longer than 0.2 seconds:** `tcp.analysis.ack_rtt > 0.2` The way is long, or the other side is busy.
- **Looking up a name took long:** `dns.time > 0.1` The address book (DNS) is slow, not the site.
- **The receiver is full:** `tcp.analysis.zero_window` It says: stop, I cannot take more.
- **A web page answered late:** `http.time > 1` Only pages without a lock.
- **Someone still waits for a lost packet:** `tcp.analysis.duplicate_ack` It repeats: I have only this much.
- **Everything that Wireshark finds strange:** `tcp.analysis.flags` Lost, repeated, out of order, full.
- **Names that were looked up:** `dns.flags.response == 0` Each question to the address book (DNS).
- **Names that do not exist:** `dns.flags.rcode == 3` The answer was: no such name.
- **All talk about names:** `dns` Questions and answers.
- **Names of devices nearby:** `mdns` Devices tell their names in the local network.
- **Which sites are opened:** `tls.handshake.type == 1` The first letter of a locked talk names the site.
- **Everything with a lock (TLS):** `tls` You see size and time, not the content.
- **An old, weak lock was chosen:** `tls.handshake.type == 2 && tls.handshake.version < 0x0303` TLS 1.1 or older.
- **A lock was refused:** `tls.alert_message` One side sent an alert.
- **Web pages without a lock:** `http` Others on the way can read them.
- **Something was asked from a web page:** `http.request` The address of the page is readable.
- **Something was sent to a web page:** `http.request.method == "POST"` For example a login form without a lock.
- **A web page said: error:** `http.response.code >= 400` Not found, not allowed, or broken.
- **A password in a web address or header:** `http.authorization` Basic login, readable for all on the way.
- **A password to an old file server (FTP):** `ftp.request.command == "PASS"` It goes as readable text.
- **Everything of telnet:** `telnet` Each letter goes as readable text.
- **Two sides start to talk:** `tcp.flags.syn == 1 && tcp.flags.ack == 0` The question: can we talk?
- **A door was closed:** `tcp.flags.reset == 1` The answer: no, or I stop here.
- **A door is open:** `tcp.flags.syn == 1 && tcp.flags.ack == 1` The answer to: can we talk?
- **Two sides stop to talk:** `tcp.flags.fin == 1` One says: I am done.
- **Calls: are you there? (ping):** `icmp.type == 8 || icmp.type == 0` Question and answer.
- **Something could not be reached:** `icmp.type == 3` A router or a device says so.
- **Who has this address?:** `arp` Devices ask before they talk in the same network (ARP).
- **A device asks for an address (DHCP):** `dhcp` It joins the network now.
- **Printing:** `ipp` Without a lock.
- **Printing the old way:** `tcp.port == 9100` Raw data to port 9100.
- **Shared folders (SMB):** `smb || smb2` Windows shares and most NAS devices.
- **Work on another computer (SSH):** `ssh` With a lock.
- **Fast web (QUIC):** `quic` Locked, and without TCP.
- **Large packets:** `frame.len > 1000` More than 1000 bytes: downloads, videos, copies.
- **Messages to everyone (broadcast):** `eth.dst == ff:ff:ff:ff:ff:ff` Each device in the network gets them.
- **Setting the clock:** `ntp` Questions for the time.
- **Phone calls over the network:** `sip || rtp` Who calls whom.
- **Damaged packets:** `_ws.malformed` Wireshark cannot read them completely.

## Answers

- **Lesson 1:** 185
- **Lesson 3:** `tls.handshake.type == 1`
- **Lesson 4:** `ip.addr == 192.168.1.31`
- **Lesson 5:** `dns`
- **Lesson 6:** `tcp.flags.syn == 1 && tcp.flags.ack == 0`
- **Lesson 7:** unit01
- **Lesson 8:** `tls`
- **Lesson 9:** `tcp.analysis.retransmission`
- **Lesson 10:** video.example.net
- **Lesson 11:** 3
