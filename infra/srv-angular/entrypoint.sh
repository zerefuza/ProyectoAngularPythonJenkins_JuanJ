#!/bin/bash
set -e
mkdir -p /home/deploy/.ssh
cp /keys/id_ed25519.pub /home/deploy/.ssh/authorized_keys
chown -R deploy:deploy /home/deploy/.ssh
chmod 700 /home/deploy/.ssh && chmod 600 /home/deploy/.ssh/authorized_keys
ssh-keygen -A
exec /usr/bin/supervisord -n -c /etc/supervisor/supervisord.conf