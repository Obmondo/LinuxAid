# frozen_string_literal: true

# The USB devices of a desktop or laptop: what is plugged in now, and what was in the last 7 days
# according to the kernel log. Without hubs and what is built in.
#
# {
#   '0781:5581' => {
#     'name' => 'SanDisk Ultra', 'storage' => true, 'blocked' => false, 'connected' => false, 'last_seen' => '2026-12-24',
#   },
# }
#
# The log doesn't tell if a blocked device is storage, so `storage` is left out once it's unplugged.
Facter.add(:usb_devices) do
  confine kernel: 'Linux'
  confine { !Dir.glob('/usr/share/{xsessions,wayland-sessions}/*.desktop').empty? }

  setcode do
    devices = {}

    # Oldest first, so that the last time wins:
    #   1798205053.13 host kernel: usb 3-2: New USB device found, idVendor=0781, idProduct=5581, bcdDevice= 1.00
    #   1798205053.13 host kernel: usb 3-2: Product: Ultra
    #   1798205053.13 host kernel: usb 3-2: Device is not authorized for usage
    #   1798205053.20 host kernel: usb 3-2: authorized to connect
    #   1798205054.20 host kernel: usb-storage 3-2:1.0: USB Mass Storage device detected
    # USBGuard has every device start as not authorized.
    log = Facter::Core::Execution.execute(
      "journalctl _TRANSPORT=kernel --since='-7 days' --no-pager --quiet -o short-unix " \
      "--grep='New USB device found|: (Product|Manufacturer): |USB Mass Storage device detected|scsi host[0-9]+: uas|not authorized for usage|authorized to connect' 2>/dev/null", on_fail: ''
    )
    ports = {}
    newest = nil

    log.to_s.scrub.each_line(chomp: true) do |line|
      case line
      when /^(\d+)\S* .*? usb (\S+): New USB device found, idVendor=(\h{4}), idProduct=(\h{4})/
        newest = ports[Regexp.last_match(2)] = { 'id' => "#{Regexp.last_match(3)}:#{Regexp.last_match(4)}" }
        device = devices[newest['id']] ||= { 'name' => '', 'storage' => false, 'blocked' => false, 'connected' => false }
        device['blocked'] = false
        device['last_seen'] = Time.at(Regexp.last_match(1).to_i).strftime('%F')
      when / usb (\S+): (Product|Manufacturer): (.*)/
        port = ports[Regexp.last_match(1)] or next
        port[Regexp.last_match(2)] = Regexp.last_match(3).strip
        devices[port['id']]['name'] = port.values_at('Manufacturer', 'Product').compact.uniq.join(' ')
      when / usb (\S+): (Device is not authorized for usage|authorized to connect)/
        port = ports[Regexp.last_match(1)] and devices[port['id']]['blocked'] = Regexp.last_match(2) != 'authorized to connect'
      when / usb-storage (\S+?):\S+ USB Mass Storage device detected/
        port = ports[Regexp.last_match(1)] and devices[port['id']]['storage'] = true
      when / scsi host\d+: uas/
        # This line doesn't name the port, but follows the device's own
        devices[newest['id']]['storage'] = true if newest
      end
    end

    Dir.glob('/sys/bus/usb/devices/*/idVendor').map { |file| File.dirname(file) }.each do |dir|
      read = ->(file) { File.exist?("#{dir}/#{file}") ? File.read("#{dir}/#{file}").scrub.strip : '' }
      id = "#{read.call('idVendor')}:#{read.call('idProduct')}"

      if read.call('bDeviceClass') == '09' || read.call('port/connect_type') == 'hardwired'
        devices.delete(id)
        next
      end

      # Interfaces are only in sysfs when the device is allowed, but the raw descriptors always are:
      # a length, a type (4 for an interface), and the interface class as the sixth byte
      bytes = File.binread("#{dir}/descriptors").bytes
      classes = []
      while bytes.size > 5 && bytes[0].positive?
        descriptor = bytes.shift(bytes[0])
        classes << descriptor[5] if descriptor[1] == 4
      end

      devices[id] = {
        'name'      => [read.call('manufacturer'), read.call('product')].reject(&:empty?).uniq.join(' '),
        'storage'   => classes.include?(8),
        'blocked'   => read.call('authorized') == '0',
        'connected' => true,
        'last_seen' => Time.now.strftime('%F'),
      }
    rescue SystemCallError
      # Unplugged in the meantime
      next
    end

    devices.each_value { |device| device.delete('storage') if device['blocked'] && !device['connected'] && !device['storage'] }

    # Hubs that are no longer connected can only be told by their name
    devices.reject { |_, device| !device['connected'] && device['name'].match?(/\bhub\b|host controller/i) }.sort.to_h
  end
end
