# frozen_string_literal: true

# The applications on a desktop or laptop: what somebody sees in the application menu, plus every
# snap and flatpak. The `packages` fact has all deb and rpm packages, which is far more.
#
# {
#   'package'    => { 'code' => '1.107.0-1' },
#   'snap'       => { 'firefox' => '146.0' },
#   'flatpak'    => { 'org.gimp.GIMP' => '3.0.6' },
#   'unpackaged' => ['/usr/local/share/applications/tool.desktop'],
# }
Facter.add(:applications) do
  confine kernel: 'Linux'
  confine { !Dir.glob('/usr/share/{xsessions,wayland-sessions}/*.desktop').empty? }

  run = ->(command) { Facter::Core::Execution.execute(command, on_fail: '').to_s.lines(chomp: true) }

  setcode do
    # The menu doesn't show entries with NoDisplay or Hidden
    menu = Dir.glob('/usr/{,local/}share/applications/**/*.desktop').reject do |file|
      File.read(file, encoding: 'UTF-8').scrub.match?(/^(NoDisplay|Hidden)\s*=\s*true/i)
    rescue SystemCallError
      true
    end

    owners = {}
    packages = {}

    unless menu.empty?
      files = menu.map { |file| "'#{file.gsub("'", "'\\\\''")}'" }.join(' ')

      if Facter.value(:os)['family'] == 'Debian'
        # "code: /usr/share/applications/code.desktop", with an architecture or several packages at times
        run.call("dpkg-query -S #{files} 2>/dev/null").each do |line|
          names, file = line.split(': ', 2)
          owners[file] = names.split(', ').first unless names.start_with?('diversion by')
        end
        installed = run.call("dpkg-query -W -f='${binary:Package} ${Version}\\n'").to_h { |line| line.split(' ', 2) }
        owners.each_value { |name| packages[name.sub(/:.*/, '')] = installed[name] || installed[name.sub(/:.*/, '')] }
      else
        menu.each do |file|
          name, version = run.call("rpm -qf --qf '%{NAME} %{VERSION}-%{RELEASE}\\n' '#{file.gsub("'", "'\\\\''")}' 2>/dev/null").first.to_s.split(' ', 2)
          next if version.nil? || version.include?(' ')

          owners[file] = name
          packages[name] = version
        end
      end
    end

    # Name, Version, Rev, Tracking, Publisher, Notes. The notes tell which ones only support other snaps.
    snaps = run.call('snap list 2>/dev/null').drop(1).map(&:split).reject do |fields|
      fields.size < 6 || !(fields.last.split(',') & %w[base core snapd disabled]).empty?
    end

    {
      'package'    => packages,
      'snap'       => snaps.to_h { |fields| fields.first(2) },
      'flatpak'    => run.call('flatpak list --system --app --columns=application,version 2>/dev/null').to_h { |line| (line.split("\t") + ['']).first(2) },
      'unpackaged' => menu - owners.keys,
    }.transform_values { |list| list.sort.then { |sorted| list.is_a?(Hash) ? sorted.to_h : sorted } }
  end
end
