# Install Ubuntu on a Laptop for LinuxAid

This installs Ubuntu Desktop 24.04 or later with an encrypted disk, and enrols
the laptop in LinuxAid on its first boot. After that,
[`role::workstation::developer`](../roles/workstation-developer.md) manages it.

The person who will use the laptop should do the install, because the installer
asks for their disk passphrase and password.

**The install erases the laptop's disk.**

## You Need

- A USB stick with Ubuntu Desktop, made from the
  [Ubuntu Desktop ISO](https://ubuntu.com/download/desktop). It works for every
  laptop.
- A second, small USB stick for the LinuxAid files.

## 1. Add the Laptop on obmondo.com

1. Open [Add server](https://obmondo.com/user/servers/add-server) and go through
   the steps. Name the laptop, for example `laptop01`, and add a subscription.
2. At the last step, don't run the install command. Copy the values of `TOKEN`
   and `CERTNAME` from it, for step 2.
3. Give the laptop its role, in `agents/<certname>.yaml`:

   ```yaml
   classes:
     - role::workstation::developer
   ```

## 2. Prepare the Second USB Stick

Find the stick's partition with `lsblk`, for example `/dev/sdX1`. This erases it:

```bash
sudo mkfs.vfat -n CIDATA /dev/sdX1
```

Unplug the stick and plug it back in, so that it gets mounted. Then, from a
LinuxAid checkout, put three files on it:

```bash
cd /media/$USER/CIDATA
cp ~/LinuxAid/provisioning/ubuntu-laptop/user-data .
touch meta-data
nano linuxaid.env
```

`linuxaid.env` has the two values from step 1:

```ini
CERTNAME=laptop01.your-org
TOKEN=<token>
```

The token lets a machine join as this laptop, so treat it like a password. For
the next laptop, only `linuxaid.env` changes.

## 3. Install

1. Plug in both sticks and start the laptop from the Ubuntu stick.
2. The installer asks for the language, keyboard, network, disk, account and
   timezone.
3. For the disk, keep **Erase disk and install Ubuntu**, then choose
   **Advanced features... > Use LVM and encryption**. The default is no
   encryption, and then the installation ends with "Something went wrong", with
   the reason under **Show log**. Install again in that case: the laptop does
   start, but it isn't encrypted and won't enrol.
4. Use the name from step 1 as the computer's name.
5. Restart when the installer is done, and remove both sticks.

The laptop asks for the disk passphrase at every start. If it is lost, the data
on the disk is lost too.

## 4. Check

The laptop enrols itself once it has a network connection. It retries every two
minutes, so it also works if Wi-Fi only connects after logging in. To follow it:

```bash
journalctl -u linuxaid-enroll -f
```

It is done when the log says `This laptop is enrolled in LinuxAid`. The laptop
then appears on [your servers page](https://obmondo.com/user/servers).

Finally, delete `linuxaid.env` from the stick.

## Without the Second Stick

The installer can also load `user-data` from a URL, on its page for an automated
installation. There is no `linuxaid.env` then, so run the install command from
obmondo.com on the laptop yourself.

## Related Documentation

- [Developer Workstation Role](../roles/workstation-developer.md)
- [Installation](../getting-started/installation.md)
- [Ubuntu's autoinstall reference](https://canonical-subiquity.readthedocs-hosted.com/en/latest/reference/autoinstall-reference.html)
