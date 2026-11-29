#!/usr/bin/env python3
"""Join this computer to a company or school directory (Active Directory, or
Samba acting as one), so its people log in with their work or school name and
password, as on a Windows computer joined to a domain.

  nexus-directory join     {domain, admin, password}   root: join with an IT administrator's name and password
  nexus-directory leave    {admin, password}           root: leave (the record is removed too, given the password)
  nexus-directory status                               JSON: joined, domain

Settings, Accounts runs join and leave through nexus-account (pkexec, an
administrator's password); the domain's own administrator name and password
come on standard input, never as arguments, and are passed to adcli on its
standard input. Once joined, SSSD (nix/modules/directory.nix) answers for the
domain's accounts: they log in as name@domain at the login screen's "Someone
else", their home folder is made the first time, and they can still log in
with no network once they have logged in here before.
"""
import json
import os
import re
import sys

CONF_DIR = os.environ.get("NEXUS_SSSD_CONF_DIR", "/var/lib/sssd/conf.d")
SNIPPET = "nexus-directory.conf"
KEYTAB = os.environ.get("NEXUS_KEYTAB", "/etc/krb5.keytab")
DOMAIN = re.compile(r"(?=.{3,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}")
ADMIN = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,63}")


class DirectoryError(Exception):
    pass


def run(command, input_text=None):
    import subprocess
    done = subprocess.run(command, input=input_text, capture_output=True, text=True, timeout=120)
    return done.returncode, done.stdout, done.stderr


def check_domain(domain):
    domain = str(domain or "").strip().lower().rstrip(".")
    if DOMAIN.fullmatch(domain) is None:
        raise DirectoryError("Type the directory's domain, such as corp.example.com: your IT department can tell you it.")
    return domain


def check_admin(admin, password):
    admin = str(admin or "").strip()
    if ADMIN.fullmatch(admin) is None:
        raise DirectoryError("Type the administrator's user name alone, such as jsmith, without the domain.")
    if not isinstance(password, str) or not password or "\n" in password or "\0" in password:
        raise DirectoryError("Type the administrator's password.")
    return admin


def snippet(domain):
    realm = domain.upper()
    return "\n".join([
        f"[domain/{realm}]",
        "enabled = true",
        "id_provider = ad",
        "auth_provider = ad",
        "chpass_provider = ad",
        "access_provider = ad",
        f"ad_domain = {domain}",
        f"krb5_realm = {realm}",
        "cache_credentials = true",
        "krb5_store_password_if_offline = true",
        "default_shell = /run/current-system/sw/bin/bash",
        "fallback_homedir = /home/%u@%d",
        "use_fully_qualified_names = true",
        "ldap_id_mapping = true",
        "",
    ])


def joined(conf_dir=CONF_DIR):
    """The domain this computer is joined to, or None."""
    try:
        with open(os.path.join(conf_dir, SNIPPET)) as stream:
            for line in stream:
                if line.startswith("ad_domain = "):
                    return line.split("=", 1)[1].strip()
    except OSError:
        pass
    return None


def last_line(err, fallback):
    lines = [l.strip() for l in (err or "").splitlines() if l.strip()]
    text = lines[-1] if lines else fallback
    return re.sub(r"^adcli: ", "", text)


def join(request, runner=run, conf_dir=CONF_DIR):
    domain = check_domain(request.get("domain"))
    admin = check_admin(request.get("admin"), request.get("password"))
    already = joined(conf_dir)
    if already:
        raise DirectoryError(f"This computer is already joined to {already}: leave it first.")
    status, _, err = runner(["adcli", "join", "--domain", domain, "--login-user", admin, "--stdin-password"],
                            request["password"] + "\n")
    if status != 0:
        message = last_line(err, "The directory did not answer.")
        if re.search(r"(?i)couldn't (look up|find|discover)|no such|resolv", message):
            raise DirectoryError(f"No directory called {domain} was found: check the name, and that this computer is on the "
                                 f"work or school network (or its VPN). ({message})")
        if re.search(r"(?i)password|credential|preauth|authenticat", message):
            raise DirectoryError(f"The directory did not accept {admin}'s password. ({message})")
        raise DirectoryError(f"Joining {domain} did not work: {message}")
    os.makedirs(conf_dir, mode=0o700, exist_ok=True)
    path = os.path.join(conf_dir, SNIPPET)
    temp = path + ".new"
    fd = os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as stream:
        stream.write(snippet(domain))
    os.replace(temp, path)
    runner(["systemctl", "restart", "sssd.service"])
    return {"joined": True, "domain": domain,
            "message": f"Joined {domain}. People with an account there log in as name@{domain}, under “Someone else” on the login screen."}


def leave(request, runner=run, conf_dir=CONF_DIR, keytab=KEYTAB):
    domain = joined(conf_dir)
    if not domain:
        raise DirectoryError("This computer is not joined to a directory.")
    removed = False
    if request.get("admin") or request.get("password"):
        admin = check_admin(request.get("admin"), request.get("password"))
        status, _, err = runner(["adcli", "delete-computer", "--domain", domain, "--login-user", admin, "--stdin-password"],
                                request["password"] + "\n")
        removed = status == 0
        if not removed and not request.get("anyway"):
            raise DirectoryError(f"The directory did not remove this computer: {last_line(err, 'no answer')}. "
                                 "Leave without removing it, and ask your IT department to remove it.")
    runner(["systemctl", "stop", "sssd.service"])
    for path in (os.path.join(conf_dir, SNIPPET), keytab):
        try:
            os.unlink(path)
        except FileNotFoundError:
            pass
    note = "" if removed else " Ask your IT department to remove this computer's record from the directory."
    return {"joined": False, "domain": None,
            "message": f"Left {domain}: its accounts no longer log in here. Their home folders are kept.{note}"}


def main(argv=None):
    argv = sys.argv[1:] if argv is None else argv
    command = argv[0] if argv else ""
    if command == "status":
        domain = joined()
        print(json.dumps({"joined": bool(domain), "domain": domain}))
        return 0
    if command not in ("join", "leave"):
        print(__doc__, file=sys.stderr)
        return 2
    try:
        if os.geteuid() != 0:
            raise DirectoryError("Joining a directory is done in Settings, Accounts, by an administrator.")
        request = json.loads(sys.stdin.read(8192) or "{}")
        if not isinstance(request, dict):
            raise DirectoryError("Malformed request")
        print(json.dumps((join if command == "join" else leave)(request)))
        return 0
    except DirectoryError as error:
        print(json.dumps({"error": str(error)}))
        return 1
    except ValueError:
        print(json.dumps({"error": "Malformed request"}))
        return 1


if __name__ == "__main__":
    sys.exit(main())
