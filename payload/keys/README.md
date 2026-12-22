# Root SSH keys

Put the public key(s) you want on the TV's root account here, as
`authorized_keys`, one key per line:

```sh
ssh-keygen -t ed25519 -f ~/.ssh/lg-tv-root -N ''
cp ~/.ssh/lg-tv-root.pub payload/keys/authorized_keys
```

The `sshkey` stage downloads this file and installs it as
`/home/root/.ssh/authorized_keys`. The file itself is git-ignored — public
keys are not sensitive, but they are yours, and a repo should not ship
somebody else's.
