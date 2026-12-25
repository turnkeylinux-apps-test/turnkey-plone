#!/usr/bin/python3
"""Set Plone admin password and email

Option:
    --pass=     unless provided, will ask interactively
    --email=    unless provided, will ask interactively
"""

import getopt
import os
import subprocess
import sys

from libinithooks import inithooks_cache
from libinithooks.dialog_wrapper import Dialog


def usage(s=None):
    if s:
        print("Error:", s, file=sys.stderr)
    print(f"Syntax: {sys.argv[0]} [options]", file=sys.stderr)
    print(__doc__, file=sys.stderr)
    sys.exit(1)


def main():
    try:
        opts, _ = getopt.gnu_getopt(
            sys.argv[1:], "h", ["help", "pass=", "email="])
    except getopt.GetoptError as e:
        usage(e)

    password = os.environ.get("APP_PASS", "")
    email = ""
    for opt, val in opts:
        if opt in ("-h", "--help"):
            usage()
        elif opt == "--pass":
            password = val
        elif opt == "--email":
            email = val

    dialog = Dialog("TurnKey Linux - First boot configuration")

    if not password:
        password = dialog.get_password(
            "Plone password",
            "Enter new password for the Plone 'admin' account.",
            pass_req=8)

    if not email:
        email = dialog.get_email(
            "Plone email",
            "Enter the email address used as sender by the Plone site.",
            "admin@example.com")
    inithooks_cache.write("APP_EMAIL", email)

    subprocess.run(
        ["turnkey-plone-run", "firstboot.py"],
        env={**os.environ, "PLONE_PASS": password, "PLONE_EMAIL": email},
        check=True)
    subprocess.run(["systemctl", "start", "plone.service"], check=True)


if __name__ == "__main__":
    main()
