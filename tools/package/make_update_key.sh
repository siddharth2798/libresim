#!/usr/bin/env bash
# Make the key pair that signs updates. Run it once, yourself:  tools/package/make_update_key.sh
#   private half  ~/.config/libresim/update_key.pem   protected by a passphrase you choose; never commit or share it.
#                 BACK IT UP: without it no installed game can ever be updated again.
#   public half   game/core/update/update_key.gd      commit this; the game only trusts updates signed with the other half.
# It never overwrites a key that exists.
set -euo pipefail
cd "$(dirname "$0")/../.."
KEY="${UPDATE_KEY:-$HOME/.config/libresim/update_key.pem}"
GD="${UPDATE_KEY_GD:-game/core/update/update_key.gd}"
if [ -e "$KEY" ]; then
	echo "make_update_key: $KEY exists already; a new key would cut off every installed version. Nothing changed." >&2
	exit 1
fi
command -v openssl >/dev/null || { echo "make_update_key: openssl is not installed" >&2; exit 1; }
umask 077
mkdir -p "$(dirname "$KEY")"
echo "Choose a passphrase for the release key (you type it at every release):"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -aes-256-cbc ${UPDATE_KEY_PASS:+-pass env:UPDATE_KEY_PASS} -out "$KEY.new"
echo "Once more, to write the public half:"
PUB=$(openssl pkey -in "$KEY.new" ${UPDATE_KEY_PASS:+-passin env:UPDATE_KEY_PASS} -pubout)
python3 tools/package/write_update_key.py "$GD" "$PUB"
mv "$KEY.new" "$KEY"
echo "Private key: $KEY (back it up now, with its passphrase)"
echo "Public key:  $GD (commit it)"
