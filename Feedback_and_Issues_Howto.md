# Feedback and Issues: How To

2026 turtle2a &lt;354865938+turtle2a@users.noreply.github.com&gt;

How to send feedback or report a problem with this project.

## In a browser

1. Open the repository on GitHub: <https://github.com/turtle2a/xgs-octeon-pfsense>

2. Click **Issues**, then **New issue**. A free GitHub account is needed.

3. Say what happened and what you expected. Give the appliance model, the
   pfSense version and `uname -a`.

4. Attach the logs (drag the file into the text box), or paste the text.

5. Click **Submit new issue**. Replies arrive in the same issue.

## Logs to attach

If bring-up fails, collect, as root on the appliance:

    /sbin/dmesg > /root/dmesg.txt
    /sbin/sysctl dev.xgs_octep.0.status > /root/driver-status.txt
    /sbin/sysctl dev.xgs_octep.0.links > /root/driver-links.txt
    /sbin/kldstat -n xgs_octep > /root/kldstat.txt

The driver messages are in `dmesg`. See also "Failure Logs" in the
[README](README.md).

## Before you attach anything

**Issues are public.** Remove MAC addresses, IP addresses, host names, serial
numbers and firewall rules from the logs first.

## Email

Email is not used for this project. The address in the file headers is a
GitHub privacy address and does not receive mail. Please use Issues.
