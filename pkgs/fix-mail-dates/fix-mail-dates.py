#!/usr/bin/env python3
"""Repair wrong Date headers in the Maildirs under ~/.mail.

Previews by default; --apply makes the changes, after backing up the originals.

An email is repaired when its Date is
  bulk      in a minute when many emails, in any account, got a false Date
  late      more than 2 days after the email was last received
  missing   absent or unreadable
The true date comes from the first of: a known-good copy (--reference), the
Received headers, a timestamp in the Message-ID (right to within a day). If
there is none, the email is listed as unresolved and left alone. Thread-Index
is not used: it was wrong for 9 in 10 emails tested.

Each repaired email becomes a new message, so mbsync passes it on.
"""
import argparse, collections, os, re, shutil, socket, statistics, sys, time
from email.utils import formatdate, parsedate_to_datetime

DAY = 86400
MAIL = os.path.expanduser("~/.mail")


def header(path):
    with open(path, "rb") as f:
        data = f.read(65536)
        head = re.split(rb"\r?\n\r?\n", data, maxsplit=1)
        while len(head) < 2 and (more := f.read(65536)):
            data += more
            head = re.split(rb"\r?\n\r?\n", data, maxsplit=1)
    return re.sub(rb"\r?\n[ \t]+", b" ", head[0])


def field(head, name):
    m = re.search(rb"(?mi)^" + name + rb":[ \t]*(.*)", head)
    return m and m[1].strip()


def stamp(raw):
    try:
        t = parsedate_to_datetime(raw.decode("latin1").strip()).timestamp()
    except Exception:
        return None
    return t if 0 < t < time.time() + DAY else None


def hops(head):
    times = [stamp(x.rsplit(b";", 1)[1]) for x in re.findall(rb"(?mi)^Received:(.*;.*)", head)]
    return [t for t in times if t]


def received(head, before=None):
    times = [t for t in hops(head) if not before or t < before]
    if times:
        mid = statistics.median_high(times)
        return [t for t in times if abs(t - mid) < 7 * DAY][-1]


def message_id_date(head):
    mid = field(head, rb"Message-ID") or b""
    m = re.search(rb"(?<!\d)((?:19|20)\d\d[01]\d[0-3]\d[0-2]\d[0-5]\d)(?:[0-5]\d)?(?!\d)", mid)
    try:
        return time.mktime(time.strptime(m[1].decode(), "%Y%m%d%H%M")) if m else None
    except ValueError:
        return None


def evidence(head, reference, before=None):
    for name, t in (("reference", reference.get(field(head, rb"Message-ID"))),
                    ("Received", received(head, before)),
                    ("Message-ID", message_id_date(head))):
        if t and 631152000 < t < time.time():
            return name, t
    return None, None


def maildir_files(root):
    for folder, _, names in os.walk(root):
        if os.path.basename(folder) in ("cur", "new"):
            for n in names:
                yield os.path.join(folder, n)


def load_reference(folder):
    dates = {}
    for base, _, names in os.walk(folder):
        for n in names:
            head = header(os.path.join(base, n)) if n.endswith(".eml") else b""
            mid, t = field(head, rb"Message-ID"), stamp(field(head, rb"Date") or b"")
            if mid and t:
                dates.setdefault(mid, set()).add(t)
    return dates


def scan(root):
    for path in maildir_files(root):
        try:
            head = header(path)
        except OSError:
            continue
        yield path, head, stamp(field(head, rb"Date") or b"")


def stamped_minutes(mails, reference, bulk):
    """Minutes in which many Dates are contradicted and few are borne out."""
    false, right = collections.Counter(), collections.Counter()
    for _, head, date in mails:
        if date:
            known = reference.get(field(head, rb"Message-ID"))
            true = known or received(head)
            if true:
                (false if date - true > 2 * DAY else right)[date // 60] += 1
    return {m for m, n in false.items() if n >= bulk and n > right[m]}


def examine(mails, reference, stamped):
    for path, head, date in mails:
        if date is None:
            if "/Drafts/" in path:
                continue
            reason, (source, true) = "missing", evidence(head, reference)
        elif date // 60 in stamped:
            times = hops(head)
            if times and abs(times[-1] - date) < DAY:
                continue  # really was sent then
            reason, (source, true) = "bulk", evidence(head, reference, date - 2 * DAY)
            if true and date - true < 2 * DAY:
                continue
        elif (times := hops(head)) and date - max(times) > 2 * DAY:
            reason, source, true = "late", "Received", received(head)
        else:
            continue
        yield path, reason, source, date, true


def rewrite(path, true, backup, count):
    saved = os.path.join(backup, os.path.relpath(path, MAIL))
    os.makedirs(os.path.dirname(saved), exist_ok=True)
    shutil.copy2(path, saved)
    with open(path, "rb") as f:
        data = f.read()
    end = re.search(rb"\r?\n\r?\n", data)
    cut = end.start() if end else len(data)
    head, rest = data[:cut], data[cut:]
    eol = b"\r\n" if b"\r\n" in head else b"\n"
    line = b"Date: " + formatdate(true, localtime=True).encode()
    head, n = re.subn(rb"(?mi)^Date:[^\r\n]*(?:\r?\n[ \t][^\r\n]*)*", line, head, count=1)
    if not n:
        head += eol + line
    folder, name = os.path.split(path)
    flags = name[name.index(":2,"):] if ":2," in name else ""
    new = f"{int(time.time())}.M{time.time_ns() // 1000 % 10**6}P{os.getpid()}Q{count}.{socket.gethostname()}"
    tmp = os.path.join(os.path.dirname(folder), "tmp", new)
    with open(tmp, "xb") as f:
        f.write(head + rest)
        f.flush()
        os.fsync(f.fileno())
    os.chmod(tmp, os.stat(path).st_mode & 0o777)
    os.utime(tmp, (true, true))  # Dovecot reports this as the arrival date
    os.rename(tmp, os.path.join(folder, new + flags))
    os.remove(path)


def sync_running():
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            with open(f"/proc/{pid}/comm") as f:
                if f.read().startswith((".mbsync", "mbsync", ".imapsync", "imapsync")):
                    return True
        except OSError:
            pass


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("accounts", nargs="*", help="addresses to check (default: all)")
    ap.add_argument("--apply", action="store_true", help="make the changes")
    ap.add_argument("--reference", metavar="DIR", help="folder of .eml copies with correct dates")
    ap.add_argument("--bulk", type=int, default=10, metavar="N", help="false Dates in one minute that count as bulk (default 10)")
    ap.add_argument("-v", "--verbose", action="store_true", help="list every email")
    a = ap.parse_args()
    os.umask(0o077)
    if a.apply and sync_running():
        sys.exit("A mail sync is running. Try again when it has finished.")
    roots = sorted(os.path.join(MAIL, d, u) for d in os.listdir(MAIL) if "@" not in d and not d.startswith(".")
                   and os.path.isdir(os.path.join(MAIL, d)) for u in os.listdir(os.path.join(MAIL, d)) if "@" in u)
    if missing := set(a.accounts) - {os.path.basename(r) for r in roots}:
        sys.exit("No such account in ~/.mail: " + ", ".join(missing))
    reference = load_reference(a.reference) if a.reference else {}
    backup = os.path.expanduser(time.strftime("~/mail-date-backup/%Y%m%d-%H%M%S"))
    mails = {r: list(scan(r)) for r in roots}
    stamped = stamped_minutes([m for r in roots for m in mails[r]], {}, a.bulk)
    # A copy whose own Date is a false stamp is no reference.
    reference = {k: min(t) for k, v in reference.items() if (t := [x for x in v if x // 60 not in stamped])}
    stamped |= stamped_minutes([m for r in roots for m in mails[r]], reference, a.bulk)
    fixed = left = 0
    for root in roots:
        if a.accounts and os.path.basename(root) not in a.accounts:
            continue
        tally = collections.Counter()
        for path, reason, source, date, true in examine(mails[root], reference, stamped):
            tally[f"{reason}, from {source}" if true else f"{reason}, unresolved"] += 1
            if a.verbose:
                show = lambda t: time.strftime("%Y-%m-%d %H:%M", time.localtime(t)) if t else "-"
                print(f"{reason}\t{source or 'unresolved'}\t{show(date)}\t{show(true)}\t{os.path.relpath(path, MAIL)}")
            if not true:
                left += 1
                continue
            fixed += 1
            if a.apply:
                rewrite(path, true, backup, fixed)
        if tally:
            print(os.path.basename(root) + ": " + "; ".join(f"{n} {k}" for k, n in tally.most_common()))
    print(f"{'Repaired' if a.apply else 'Would repair'} {fixed}, unresolved {left}."
          + (f" Originals: {backup}" if a.apply and fixed else "" if a.apply else " Use --apply to make the changes."))


if __name__ == "__main__":
    main()
