# Usage: systemd-email <unit>
#
# Uses the host's sendmail. Optional environment variables:
#   SYSTEMD_EMAIL_TO      recipient (default: root@localhost)
#   SYSTEMD_EMAIL_SENDER  envelope sender (default: chosen by sendmail)

unit=${1:?usage: systemd-email <unit>}

# Units don't have the setuid wrappers in $PATH.
PATH="$PATH:/run/wrappers/bin:/usr/sbin"

scope=(--user)
[[ $EUID -ne 0 ]] || scope=()

sendmail -F "(FAILURE) systemd@$(uname -n)" ${SYSTEMD_EMAIL_SENDER:+-f "$SYSTEMD_EMAIL_SENDER"} -t <<ERRMAIL
To: ${SYSTEMD_EMAIL_TO:-root@localhost}
Subject: $unit
Content-Transfer-Encoding: 8bit
Content-Type: text/plain; charset=UTF-8

$(systemctl "${scope[@]}" status --full "$unit")
ERRMAIL
