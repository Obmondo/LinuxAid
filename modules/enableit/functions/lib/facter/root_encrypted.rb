# Whether the root filesystem is on an encrypted (LUKS/dm-crypt) disk. Not set when it can't be
# told from the block devices, e.g. for a ZFS root.
Facter.add(:root_encrypted) do
  confine kernel: 'Linux'
  confine is_virtual: false

  setcode do
    # btrfs adds the subvolume: /dev/mapper/root[/@]
    source = Facter::Core::Execution.execute('findmnt -no SOURCE /', on_fail: '').strip.sub(/\[.*\]\z/, '')

    if source.start_with?('/dev/')
      types = Facter::Core::Execution.execute("lsblk -sno TYPE #{source}", on_fail: '').split
      types.include?('crypt') unless types.empty?
    end
  end
end
