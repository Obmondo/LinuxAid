# @summary Where this server copies its backups to: an S3 bucket on a backup server
#
# The copy keeps the backup when the server itself is lost. It is not the
# offsite copy, that one is made by the backup server.
#
# Only the postgres dumps (common::backup::db::pgsql) are copied so far.
#
# Give each server its own bucket, and a key that may only do s3:PutObject and
# s3:ListBucket there. S3 lets such a key overwrite objects, so turn on
# versioning for the bucket. Old backups are removed by the backup server.
#
# @param enable Whether to copy the backups to the backup server. Defaults to false.
#
# @param endpoint The S3 endpoint URL of the backup server.
#
# @param bucket The bucket of this server as an s3:// URI, trailing slash required.
#
# @param access_key_id The S3 access key.
#
# @param secret_access_key The S3 secret for that key. Keep it in eyaml.
#
# @param encrypt_params The list of params, which needs to be encrypted
#
# @groups general enable, encrypt_params
#
# @groups storage endpoint, bucket
#
# @groups credentials access_key_id, secret_access_key
#
# @encrypt_params secret_access_key
#
class common::backup::push (
  Boolean                                                 $enable            = false,
  Optional[Stdlib::HTTPUrl]                               $endpoint          = undef,
  Optional[Pattern[/\As3:\/\/[a-z0-9][a-z0-9.\-]*\/\z/]] $bucket            = undef,
  Optional[String[1]]                                     $access_key_id     = undef,
  Optional[String[1]]                                     $secret_access_key = undef,
  Eit_types::Encrypt::Params                              $encrypt_params    = ['secret_access_key'],
) {
  $_complete = $endpoint and $bucket and $access_key_id and $secret_access_key
  confine($enable, !$_complete, '`endpoint`, `bucket`, `access_key_id` and `secret_access_key` must be set if push is enabled')

  $credentials_file = "${common::backup::conf_dir}/backup-push.credentials"

  if $enable {
    include common::backup::offsite_upload
    contain common::backup::aws_cli
  }

  file { $credentials_file:
    ensure    => ensure_file($enable),
    owner     => 'root',
    group     => 'root',
    mode      => '0600',
    show_diff => false,
    content   => Sensitive(@("EOT")),
      # THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
      [default]
      aws_access_key_id = ${access_key_id}
      aws_secret_access_key = ${secret_access_key}
      | EOT
  }
}
