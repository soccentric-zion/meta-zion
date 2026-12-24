# The persistent journal is the system log. Without this the base system falls
# back to BusyBox syslogd and klogd whenever no other logger is installed, and
# klogd copies the kernel log into the journal, which already reads it.
# Developer images install rsyslog themselves.
VIRTUAL-RUNTIME_base-utils-syslog = ""
