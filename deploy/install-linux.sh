#!/usr/bin/env sh
# Installs or upgrades the RVM runtime. Safe to run again: the machine's own
# config and secrets in /etc/reloop are never overwritten.
set -eu

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root"
  exit 1
fi
cd "$(dirname "$0")/.."

if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))'; then
  echo "Runtime RVM membutuhkan Python 3.11 atau lebih baru"
  exit 1
fi

# Runs both services; its home holds the runtime data and the kiosk profile.
if ! id reloop >/dev/null 2>&1; then
  useradd --system --user-group --home-dir /var/lib/reloop --shell /usr/sbin/nologin reloop
fi
for group in gpio i2c video; do
  if getent group "$group" >/dev/null; then
    usermod -aG "$group" reloop
  fi
done

install -d -o reloop -g reloop /opt/reloop /etc/reloop /var/lib/reloop /var/log/reloop
cp -r rvm /opt/reloop/
python3 -m venv /opt/reloop/.venv
/opt/reloop/.venv/bin/pip install -r /opt/reloop/rvm/requirements.txt

umask 077
if [ ! -f /etc/reloop/rvm.json ]; then
  # The service may write to /var/lib/reloop only.
  sed 's#"data/#"/var/lib/reloop/#' rvm/config.example.json > /etc/reloop/rvm.json
fi
if [ ! -f /etc/reloop/rvm.env ]; then
  cat > /etc/reloop/rvm.env <<'ENV'
# Mode prod: hapus tanda # dan isi nilainya. Secret di sini menggantikan
# machine_secret dan server_url di rvm.json.
#RVM_ENV=prod
#RVM_SERVER_URL=https://your-server.example.com
#RVM_MACHINE_SECRET=
ENV
fi
chown root:reloop /etc/reloop/rvm.json /etc/reloop/rvm.env
chmod 640 /etc/reloop/rvm.json /etc/reloop/rvm.env

install -m 644 deploy/reloop-rvm.service deploy/reloop-kiosk.service /etc/systemd/system/
systemctl daemon-reload
echo "Mesin GPIO: pasang juga driver sensor di /opt/reloop/.venv (lihat rvm/requirements.txt)."
echo "Edit /etc/reloop/rvm.json (dan rvm.env untuk mode prod), then run:"
echo "systemctl enable reloop-rvm reloop-kiosk && systemctl restart reloop-rvm reloop-kiosk"
