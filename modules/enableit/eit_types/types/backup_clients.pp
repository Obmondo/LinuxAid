# The servers that push their backups to a backup server, by bucket name
type Eit_types::Backup_clients = Hash[
  Pattern[/\A[a-z0-9][a-z0-9-]{1,61}[a-z0-9]\z/],
  Struct[{
    access_key_id     => Pattern[/\A[A-Za-z0-9_-]{3,}\z/],
    secret_access_key => String[8],
  }]
]
