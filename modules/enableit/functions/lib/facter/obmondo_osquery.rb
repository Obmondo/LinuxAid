# frozen_string_literal: true

# obmondo_osquery runs the named osquery queries in
# /etc/obmondo/osquery/queries.json (written by common::monitor::osquery) and
# returns the rows of each query:
#
#   { "<name>" => { "status" => "ok" or "error",
#                   "error" => "<one line, only on error>",
#                   "rows" => [ { "<column>" => "<value>" }, ... ],
#                   "truncated" => true or false } }
#
# The query file holds { "<name>": { "sql": "...", "timeout": 10, "max_rows": 500 } },
# where timeout (seconds) and max_rows are optional. The fact is absent when
# the query file or osqueryi is missing, and is { "error" => "<one line>" }
# when the query file can't be used. It never raises.
#
# The value goes to PuppetDB on every run. So rows are sorted and capped, and
# the cmdline, environment and env columns are always dropped: they can hold
# secrets.

require 'json'
require 'open3'

# Helpers for the obmondo_osquery fact.
module ObmondoOsquery
  # A query or the query file can't be used; the message is the error line.
  class QueryError < StandardError; end

  module_function

  def config_file
    '/etc/obmondo/osquery/queries.json'
  end

  def secret_columns
    %w[cmdline environment env]
  end

  def binary
    Facter::Core::Execution.which('osqueryi') ||
      ['/opt/osquery/bin/osqueryi'].find { |path| File.executable?(path) }
  end

  def resolve
    osqueryi = binary
    return nil unless osqueryi && File.file?(config_file)

    queries = JSON.parse(File.read(config_file, encoding: 'UTF-8'))
    raise QueryError, 'expected a JSON object of named queries' unless queries.is_a?(Hash)
    raise QueryError, 'the query name "error" is reserved' if queries.key?('error')

    queries.keys.sort.map { |name| [name, query(osqueryi, queries[name])] }.to_h
  rescue StandardError => e
    { 'error' => one_line("#{config_file}: #{e.message}") }
  end

  def query(osqueryi, definition)
    raise QueryError, 'expected an object with "sql"' unless definition.is_a?(Hash)

    sql = definition['sql']
    timeout = definition.fetch('timeout', 10)
    max_rows = definition.fetch('max_rows', 500)
    raise QueryError, '"sql" must be a non-empty string' unless sql.is_a?(String) && !sql.strip.empty?
    raise QueryError, '"timeout" must be a positive integer' unless timeout.is_a?(Integer) && timeout.positive?
    raise QueryError, '"max_rows" must be a positive integer' unless max_rows.is_a?(Integer) && max_rows.positive?

    rows = run(osqueryi, sql, timeout).map { |row| clean(row) }.sort_by { |row| JSON.generate(row) }
    { 'status' => 'ok', 'rows' => rows.first(max_rows), 'truncated' => rows.length > max_rows }
  rescue StandardError => e
    { 'status' => 'error', 'error' => one_line(e.message), 'rows' => [], 'truncated' => false }
  end

  # Runs osqueryi without a shell, so the SQL needs no quoting and a timeout
  # kills osqueryi itself. Returns the rows; raises QueryError on failure.
  def run(osqueryi, sql, timeout)
    output, errors, status = Open3.popen3(osqueryi, '--json', sql) do |stdin, stdout, stderr, wait|
      stdin.close
      readers = [stdout, stderr].map { |io| Thread.new { io.read } }
      unless wait.join(timeout)
        begin
          Process.kill('KILL', wait.pid)
        rescue Errno::ESRCH
          nil # it exited just now
        end
        readers.each do |reader|
          reader.kill
          reader.join
        end
        raise QueryError, "timed out after #{timeout}s"
      end
      readers.map(&:value) + [wait.value]
    end
    raise QueryError, failure(errors, status) unless status.success?

    rows = begin
      JSON.parse(utf8(output))
    rescue JSON::ParserError
      # The parser message quotes the output, which may hold anything.
      raise QueryError, 'osqueryi returned invalid JSON'
    end
    unless rows.is_a?(Array) && rows.all? { |row| row.is_a?(Hash) }
      raise QueryError, 'osqueryi returned no list of rows'
    end

    rows
  end

  # Drops the secret columns and orders the rest by name.
  def clean(row)
    row.reject { |column, _| secret_columns.include?(column.downcase) }.sort.to_h
  end

  # osqueryi's own "Error: ..." line, else the exit status. Both are free of
  # pids and times, so a failing query doesn't change the fact on every run.
  def failure(errors, status)
    line = utf8(errors).lines.map(&:strip).find { |l| l.start_with?('Error') }
    return line if line
    return "osqueryi exited with status #{status.exitstatus}" if status.exitstatus

    "osqueryi was killed by signal #{status.termsig}"
  end

  def utf8(text)
    text.to_s.dup.force_encoding(Encoding::UTF_8).scrub
  end

  def one_line(text)
    line = utf8(text).strip.lines.first.to_s.strip
    line.empty? ? 'unknown error' : line[0, 200]
  end
end

Facter.add(:obmondo_osquery) do
  confine kernel: 'Linux'
  setcode { ObmondoOsquery.resolve }
end
