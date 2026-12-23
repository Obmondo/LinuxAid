# @summary A regex (Go RE2) matching whole systemd unit names, e.g. 'vsts[.]agent[.].*[.]service'.
#
# It is passed unquoted on the node_exporter ExecStart line, so characters systemd
# treats specially there are not allowed: whitespace, quotes, '\', '%' and '$'.
# Use a character class instead of a backslash escape: '[.]' rather than '\.'.
type Monitor::Unit_regex = Pattern[/\A[^\s'"\\%$]+\z/]
