#!/usr/bin/python3
# THIS FILE IS MANAGED BY LINUXAID. CHANGES WILL BE LOST.
"""Runs on the backup server that other servers push their backups to.

For every server in the config it
  1. creates the bucket, with versioning, and a key that can only add files
  2. checks new backups against their checksums and copies them offsite
  3. removes old backups, here and offsite

The pushing servers are not trusted: a hacked one must not be able to get its
older backups removed or put files outside its own part of the offsite bucket.
So ages come from the storage server, never from file names, and a backup that
is not offsite yet is kept.

A backup is a set, <bucket>/<set>/, written by obmondo-offsite-upload: the
files, SHA256SUMS, and .complete, which is written last.
"""
import datetime
import hashlib
import hmac
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request

CONFIG = '/etc/obmondo/backup-server.json'
STATE = '/var/lib/obmondo-backup-server/state.json'
AWS = '/opt/obmondo/bin/obmondo-aws'
UPLOAD = '/opt/obmondo/bin/obmondo-offsite-upload'
METRICS_DIR = '/var/lib/node_exporter/textfile_collector'
REGION = 'us-east-1'
SET_NAME = re.compile(r'[A-Za-z0-9][A-Za-z0-9._-]*')
# An upload that was cut off leaves its parts behind, taking up space unseen
UPLOAD_MAX_AGE = 7
NOW = datetime.datetime.now(datetime.timezone.utc)


class Failure(Exception):
    pass


def log(message):
    print(message, flush=True)


class S3:
    """One S3 endpoint and key, through aws-cli."""

    def __init__(self, config, workdir, name):
        self.endpoint = config['endpoint'].rstrip('/')
        self.key = config['access_key_id']
        self.secret = config['secret_access_key']
        self.credentials = os.path.join(workdir, name + '.credentials')
        self.config = os.path.join(workdir, name + '.config')
        with open(self.credentials, 'w') as f:
            f.write('[default]\naws_access_key_id = %s\naws_secret_access_key = %s\n'
                    % (self.key, self.secret))
        with open(self.config, 'w') as f:
            f.write('[default]\nregion = %s\nmax_attempts = 5\n'
                    'request_checksum_calculation = when_required\n'
                    'response_checksum_validation = when_required\n' % REGION)

    def aws(self, *args):
        env = {'PATH': '/usr/bin:/bin', 'LANG': 'C.UTF-8',
               'AWS_SHARED_CREDENTIALS_FILE': self.credentials,
               'AWS_CONFIG_FILE': self.config}
        run = subprocess.run([AWS, *args, '--endpoint-url', self.endpoint], env=env,
                             stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if run.returncode != 0:
            raise Failure('aws %s: %s' % (' '.join(args[:2]), run.stderr.decode(errors='replace').strip()))
        return run.stdout.decode()

    def api(self, command, *args):
        out = self.aws('s3api', command, *args, '--output', 'json')
        return json.loads(out) if out.strip() else {}

    def rustfs_admin(self, path, query, body=None):
        """The admin API of rustfs, for keys and policies. It wants the same
        signature as S3, which aws-cli cannot make for other paths."""
        data = json.dumps(body).encode() if body is not None else b''
        time = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%SZ')
        host = urllib.parse.urlsplit(self.endpoint).netloc
        path = '/rustfs/admin/v3/' + path
        query = '&'.join('%s=%s' % (k, urllib.parse.quote(v, safe='')) for k, v in sorted(query.items()))
        sha = hashlib.sha256(data).hexdigest()
        signed = 'host;x-amz-content-sha256;x-amz-date'
        request = '\n'.join(['PUT', path, query, 'host:' + host, 'x-amz-content-sha256:' + sha,
                             'x-amz-date:' + time, '', signed, sha])
        scope = '%s/%s/s3/aws4_request' % (time[:8], REGION)
        to_sign = '\n'.join(['AWS4-HMAC-SHA256', time, scope, hashlib.sha256(request.encode()).hexdigest()])
        key = ('AWS4' + self.secret).encode()
        for part in scope.split('/'):
            key = hmac.new(key, part.encode(), hashlib.sha256).digest()
        signature = hmac.new(key, to_sign.encode(), hashlib.sha256).hexdigest()
        req = urllib.request.Request(self.endpoint + path + '?' + query, data=data, method='PUT', headers={
            'x-amz-date': time,
            'x-amz-content-sha256': sha,
            'Authorization': 'AWS4-HMAC-SHA256 Credential=%s/%s, SignedHeaders=%s, Signature=%s'
                             % (self.key, scope, signed, signature)})
        try:
            with urllib.request.urlopen(req, timeout=60):
                pass
        except urllib.error.HTTPError as e:
            raise Failure('rustfs %s: %s %s' % (path, e.code, e.read()[:300].decode(errors='replace')))
        except OSError as e:
            raise Failure('rustfs %s: %s' % (path, e))


def age(timestamp):
    """Days since an S3 timestamp."""
    time = datetime.datetime.strptime(timestamp[:19], '%Y-%m-%dT%H:%M:%S')
    return (NOW - time.replace(tzinfo=datetime.timezone.utc)).total_seconds() / 86400


def setup(server, bucket, client, exists):
    if not exists:
        server.api('create-bucket', '--bucket', bucket)
        log('%s: created the bucket' % bucket)
    # The key can overwrite files, so the versions before that are kept
    server.api('put-bucket-versioning', '--bucket', bucket,
               '--versioning-configuration', 'Status=Enabled')
    policy = 'backup-push-' + bucket
    server.rustfs_admin('add-user', {'accessKey': client['access_key_id']},
                        {'secretKey': client['secret_access_key'], 'status': 'enabled'})
    server.rustfs_admin('add-canned-policy', {'name': policy}, {
        'Version': '2012-10-17',
        'Statement': [
            {'Effect': 'Allow', 'Action': ['s3:PutObject'], 'Resource': ['arn:aws:s3:::%s/*' % bucket]},
            {'Effect': 'Allow', 'Action': ['s3:ListBucket'], 'Resource': ['arn:aws:s3:::%s' % bucket]},
        ]})
    server.rustfs_admin('set-user-or-group-policy', {
        'policyName': policy, 'userOrGroup': client['access_key_id'], 'isGroup': 'false'})


def find_sets(s3, bucket, prefix='', versions=True):
    """All sets under the prefix: name -> {files, objects, age, complete}."""
    sets = {}
    if versions:
        listing = s3.api('list-object-versions', '--bucket', bucket, '--prefix', prefix)
        objects = listing.get('Versions') or []
        markers = listing.get('DeleteMarkers') or []
    else:
        objects = s3.api('list-objects-v2', '--bucket', bucket, '--prefix', prefix).get('Contents') or []
        markers = []
    for o in objects + markers:
        name, _, filename = o['Key'][len(prefix):].partition('/')
        found = sets.setdefault(name, {'files': {}, 'objects': [], 'age': None, 'complete': False})
        found['objects'].append({'Key': o['Key'], 'VersionId': o.get('VersionId') or 'null'})
        days = age(o['LastModified'])
        found['age'] = days if found['age'] is None else min(found['age'], days)
        if 'Size' in o and o.get('IsLatest', True):
            found['files'][filename] = o['Size']
            if filename == '.complete':
                found['completed'] = days
    for found in sets.values():
        found['complete'] = '.complete' in found['files'] and 'SHA256SUMS' in found['files']
    return sets


def download(server, bucket, name, files, target):
    """Downloads a set and checks it. Returns the paths of its files."""
    need = sum(files.values())
    free = shutil.disk_usage(target).free
    if need * 1.05 > free:
        raise Failure('needs %d MB in %s, only %d MB free' % (need >> 20, target, free >> 20))

    def get(filename):
        path = os.path.join(target, filename)
        server.aws('s3', 'cp', 's3://%s/%s/%s' % (bucket, name, filename), path, '--only-show-errors')
        return path

    if files['SHA256SUMS'] > 1 << 20:
        raise Failure('SHA256SUMS is too big')
    with open(get('SHA256SUMS'), encoding='utf-8', errors='surrogateescape') as f:
        lines = f.read().splitlines()
    paths = []
    for line in lines:
        checksum, _, filename = line.partition('  ')
        if not filename or '/' in filename or filename[0] in '.-' or filename == 'SHA256SUMS':
            raise Failure('bad line in SHA256SUMS: %r' % line)
        if filename not in files:
            raise Failure('%s is missing' % filename)
        path = get(filename)
        digest = hashlib.sha256()
        with open(path, 'rb') as f:
            for block in iter(lambda: f.read(1 << 20), b''):
                digest.update(block)
        if digest.hexdigest() != checksum:
            raise Failure('the checksum of %s does not match' % filename)
        paths.append(path)
    if not paths:
        raise Failure('SHA256SUMS is empty')
    return paths


def copy_offsite(server, offsite, config, bucket, sets, workdir):
    """Copies the sets that are not offsite yet. Returns what is there after."""
    target = config['offsite']
    prefix = bucket + '/'
    there = {n for n, s in find_sets(offsite, target['bucket'], prefix, versions=False).items() if s['complete']}
    failed = False
    # Oldest first: offsite their age is the time of the copy, and remove_old
    # there has to see them in the same order
    todo = sorted((n for n in sets if sets[n]['complete'] and n not in there),
                  key=lambda n: sets[n]['completed'], reverse=True)
    for name in todo:
        found = sets[name]
        # Would be removed from there again right away
        if target['retention'] and found['completed'] > target['retention']:
            continue
        try:
            if not SET_NAME.fullmatch(name):
                raise Failure('not a valid name')
            with tempfile.TemporaryDirectory(dir=workdir) as tmp:
                paths = download(server, bucket, name, found['files'], tmp)
                run = subprocess.run([
                    UPLOAD, '--job', bucket, '--name', prefix + name, '--rotate-prefix', prefix,
                    '--bucket', 's3://%s/' % target['bucket'], '--endpoint', offsite.endpoint,
                    '--credentials', offsite.credentials, '--keep', '0', '--', *paths],
                    env={**os.environ, 'LANG': 'C.UTF-8'}, stdin=subprocess.DEVNULL)
                if run.returncode != 0:
                    raise Failure('the upload failed')
            there.add(name)
        except Failure as e:
            log('%s: ERROR: %s was not copied offsite: %s' % (bucket, name, e))
            failed = True
    return there, failed


def remove_old(s3, bucket, sets, retention, keep, required=None):
    """Removes the sets older than retention days, but never the newest `keep`
    complete ones, nor those a `required` check still wants."""
    complete = sorted((n for n in sets if sets[n]['complete']), key=lambda n: sets[n]['completed'])
    for name, found in sorted(sets.items()):
        days = found['completed'] if found['complete'] else found['age']
        if days <= retention or name in complete[:keep]:
            continue
        if found['complete'] and required and not required(name, found):
            log('%s: keeping %s, it is not offsite yet' % (bucket, name))
            continue
        objects = found['objects']
        for i in range(0, len(objects), 1000):
            with tempfile.NamedTemporaryFile('w', suffix='.json') as f:
                json.dump({'Objects': objects[i:i + 1000], 'Quiet': True}, f)
                f.flush()
                errors = s3.api('delete-objects', '--bucket', bucket, '--delete', 'file://' + f.name).get('Errors')
            if errors:
                raise Failure('could not remove %s: %s' % (name, errors[0]))
        log('%s: removed %s, %d days old' % (bucket, name or 'unnamed files', days))


def abort_old_uploads(server, bucket):
    for upload in server.api('list-multipart-uploads', '--bucket', bucket).get('Uploads') or []:
        if age(upload['Initiated']) > UPLOAD_MAX_AGE:
            server.api('abort-multipart-upload', '--bucket', bucket, '--key', upload['Key'],
                       '--upload-id', upload['UploadId'])
            log('%s: removed an unfinished upload of %s' % (bucket, upload['Key']))


def metrics_file(bucket):
    return os.path.join(METRICS_DIR, 'offsite_backup_%s.prom' % bucket)


def start_metrics(bucket, created):
    """obmondo-offsite-upload writes the metrics after each copy. Until there is
    one, count from the creation of the bucket, so that a server whose backups
    never arrive alerts as well."""
    if os.path.isdir(METRICS_DIR) and not os.path.exists(metrics_file(bucket)):
        time = datetime.datetime.strptime(created[:19], '%Y-%m-%dT%H:%M:%S').replace(tzinfo=datetime.timezone.utc)
        path = metrics_file(bucket)
        with open(path + '.tmp', 'w') as f:
            f.write('offsite_backup_last_success_timestamp_seconds{backup="%s"} %d\n' % (bucket, time.timestamp()))
        os.chmod(path + '.tmp', 0o644)
        os.rename(path + '.tmp', path)


def handle(server, offsite, config, bucket, client, created, workdir):
    failed = False
    try:
        setup(server, bucket, client, created is not None)
    except Failure as e:
        # The backups that are there already still need their copy
        log('%s: ERROR: setup failed: %s' % (bucket, e))
        failed = True
    if created is None:
        return failed

    sets = find_sets(server, bucket)
    required = None
    if offsite:
        target = config['offsite']
        start_metrics(bucket, created)
        there, copy_failed = copy_offsite(server, offsite, config, bucket, sets, workdir)
        failed = failed or copy_failed

        def required(name, found):
            return name in there or (target['retention'] and found['completed'] > target['retention'])

        if target['retention']:
            remove_old(offsite, target['bucket'], find_sets(offsite, target['bucket'], bucket + '/'),
                       target['retention'], config['keep'])
    remove_old(server, bucket, sets, config['retention'], config['keep'], required)
    abort_old_uploads(server, bucket)
    return failed


def main():
    with open(CONFIG) as f:
        config = json.load(f)
    try:
        with open(STATE) as f:
            state = json.load(f)
    except FileNotFoundError:
        state = {'keys': [], 'metrics': []}
    failed = False
    clients = config['clients']

    with tempfile.TemporaryDirectory(dir=config['work_dir'], prefix='backup-server.') as workdir:
        server = S3(config['server'], workdir, 'server')
        offsite = S3(config['offsite'], workdir, 'offsite') if config['offsite'] else None
        buckets = {b['Name']: b['CreationDate'] for b in server.api('list-buckets').get('Buckets') or []}

        # Servers that were taken out of the config lose their key. Their
        # backups stay until somebody removes the bucket.
        keys = [c['access_key_id'] for c in clients.values()]
        remaining = []
        for key in state['keys']:
            if key not in keys:
                try:
                    server.rustfs_admin('set-user-status', {'accessKey': key, 'status': 'disabled'})
                    log('disabled the key %s' % key)
                except Failure as e:
                    log('ERROR: could not disable the key %s: %s' % (key, e))
                    remaining.append(key)
                    failed = True
        metrics = sorted(clients) if offsite else []
        for bucket in state['metrics']:
            if bucket not in metrics and os.path.exists(metrics_file(bucket)):
                os.unlink(metrics_file(bucket))
        # Before the work, so a key is never forgotten
        os.makedirs(os.path.dirname(STATE), mode=0o700, exist_ok=True)
        with open(STATE + '.tmp', 'w') as f:
            json.dump({'keys': keys + remaining, 'metrics': metrics}, f)
        os.rename(STATE + '.tmp', STATE)

        for bucket, client in sorted(clients.items()):
            try:
                failed = handle(server, offsite, config, bucket, client, buckets.get(bucket), workdir) or failed
            except Failure as e:
                log('%s: ERROR: %s' % (bucket, e))
                failed = True
    return 1 if failed else 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except Failure as error:
        log('ERROR: %s' % error)
        sys.exit(1)
