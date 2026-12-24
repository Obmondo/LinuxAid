# @summary Where the backup server copies its backups to: an S3 bucket at another location
#
# Only used on a backup server (common::backup::server). All servers go in one
# bucket, each under its own name.
#
# With a retention the key needs to list, add and delete files and versions.
# Without one it only has to list and add files, and removing old backups is
# up to the other side.
#
# @param enable Whether to copy the backups offsite. Defaults to false.
#
# @param endpoint The S3 endpoint URL of the offsite storage.
#
# @param bucket The offsite bucket as an s3:// URI, trailing slash required. It has to exist.
#
# @param access_key_id The S3 access key.
#
# @param secret_access_key The S3 secret for that key. Keep it in eyaml.
#
# @param retention Days to keep the backups offsite. 0 never removes any.
#
# @param encrypt_params The list of params, which needs to be encrypted
#
# @groups general enable, encrypt_params
#
# @groups storage endpoint, bucket, retention
#
# @groups credentials access_key_id, secret_access_key
#
# @encrypt_params secret_access_key
#
class common::backup::offsite (
  Boolean                                                $enable            = false,
  Optional[Stdlib::HTTPUrl]                              $endpoint          = undef,
  Optional[Pattern[/\As3:\/\/[a-z0-9][a-z0-9.\-]*\/\z/]] $bucket            = undef,
  Optional[String[1]]                                    $access_key_id     = undef,
  Optional[String[1]]                                    $secret_access_key = undef,
  Integer[0]                                             $retention         = 90,
  Eit_types::Encrypt::Params                             $encrypt_params    = ['secret_access_key'],
) {
  $_complete = $endpoint and $bucket and $access_key_id and $secret_access_key
  confine($enable, !$_complete, '`endpoint`, `bucket`, `access_key_id` and `secret_access_key` must be set if offsite is enabled')
}
