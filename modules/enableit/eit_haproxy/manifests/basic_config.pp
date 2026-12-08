# @summary Class for Haproxy Basic Config Setup
#
# @param domains The domains to be managed by haproxy.
#
# @param listens The listening configurations for haproxy. Defaults to an empty hash.
#
# @param ddos_protection Boolean to enable or disable DDoS protection. Defaults to false.
#
# @param https Boolean to enable or disable HTTPS. Defaults to true.
#
# @param http Boolean to enable or disable HTTP. Defaults to false.
#
# @param use_hsts Boolean to enable or disable HSTS. Defaults to true.
#
# @param use_lets_encrypt Boolean to enable or disable Let's Encrypt. Defaults to true.
#
# @param mode The mode of haproxy. Defaults to 'http'.
#
# @param listen_on The IP addresses for haproxy to listen on. Defaults to ['0.0.0.0'].
#
# @param encryption_ciphers The encryption ciphers to use. Defaults to 'Modern'.
#
# @param version The version of haproxy. Defaults to '3.2.0'.
#
# @param native_acme Internal switch for native ACME mode.
#
# @param acme_contact The contact email for Let's Encrypt ACME. Defaults to 'ops@enableit.dk'.
#
# @param acme_ca The ACME CA directory URL used internally.
#
# @groups security ddos_protection, https, use_hsts, use_lets_encrypt, encryption_ciphers, acme_contact
#
# @groups networking domains, listens, listen_on
#
# @groups configuration version
#
# @groups mode mode, http
#
class eit_haproxy::basic_config (
  Eit_haproxy::Domains          $domains,
  Eit_haproxy::Listen           $listens            = {},
  Boolean                       $ddos_protection    = false,
  Boolean                       $https              = true,
  Boolean                       $http               = false,
  Boolean                       $use_hsts           = true,
  Boolean                       $use_lets_encrypt   = false,
  Enum['http','tcp']            $mode               = 'http',
  Array[Stdlib::IP::Address,1]  $listen_on          = ['0.0.0.0'],
  Enum['Modern','Intermediate'] $encryption_ciphers = 'Modern',
  Eit_types::Version            $version            = 'latest',
  Boolean                       $native_acme        = true,
  Eit_types::Email              $acme_contact       = $eit_haproxy::acme_contact,
  String                        $acme_ca            = 'https://acme-v02.api.letsencrypt.org/directory',
) {
  $_use_native_acme = $native_acme

  # https://wiki.mozilla.org/Security/Server_Side_TLS
  # Strong == Intermediate
  # Strict == Modern
  $_cipher_profiles = {
    'Intermediate' => {
      'ssl-default-bind-ciphers'      => 'DEFAULT:@SECLEVEL=0',
      'ssl-default-bind-options'      => 'no-sslv3 no-tls-tickets',
    },
    'Modern' => {
      'ssl-default-bind-ciphers' => 'ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305:ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-SHA384:ECDHE-RSA-AES256-SHA384:ECDHE-ECDSA-AES128-SHA256:ECDHE-RSA-AES128-SHA256', #lint:ignore:140chars
      'ssl-default-bind-options' => 'no-sslv3 no-tlsv10 no-tlsv11 no-tls-tickets',
      'ssl-default-bind-ciphersuites' => 'TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384:TLS_CHACHA20_POLY1305_SHA256',
    },
  }

  $_ssl_options = case $encryption_ciphers {
    'Intermediate': {
      $_cipher_profiles['Intermediate']
    }
    'Modern': {
      $_cipher_profiles['Modern']
    }
    default: {
      fail("${encryption_ciphers} is not supported")
    }
  }

  $_native_acme_global_options = if $_use_native_acme {
    {
      'expose-experimental-directives'  => '',
      # renewals are driven by haproxy-acme-renew.timer (eit_haproxy::native_acme)
      'acme.scheduler'                  => 'off',
      'ssl-default-bind-ciphersuites'   => 'TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384:TLS_CHACHA20_POLY1305_SHA256',
    }
  } else {
    {}
  }

  # httpclient.* only exists from HAProxy 2.5; older versions (e.g. 1.8 on EL8)
  # refuse to start with an unknown global keyword. Prefer the installed version,
  # fall back to the requested one; keep the option when neither is known.
  $_effective_version = pick($facts.dig('haproxy_version'), $version)
  $_httpclient_global_options = if $_effective_version =~ /^\d+(\.\d+)*/ and versioncmp(String($_effective_version), '2.5') < 0 {
    {}
  } else {
    { 'httpclient.resolvers.prefer' => 'ipv4' }
  }

  # Default copied from haproxy::params
  class { 'haproxy':
    package_ensure  => $version,
    global_options   => {
      'log'                       => '127.0.0.1 local0', # 'stdout format short daemon debug' for hard logs
      'crt-base'                  => '/etc/ssl/private',
      'chroot'                    => '/var/lib/haproxy',
      'pidfile'                   => '/var/run/haproxy.pid',
      'maxconn'                   => '4000',
      'user'                      => 'haproxy',
      'group'                     => 'haproxy',
      'daemon'                    => '',
      'stats'                     => 'socket /var/run/haproxy.sock mode 600 level admin',
      'tune.ssl.default-dh-param' => '2048',
    } + $_httpclient_global_options + $_ssl_options + $_native_acme_global_options,
    defaults_options => {
      'log'     => 'global',
      'stats'   => 'enable',
      'option'  => [
        'redispatch',
        'forwardfor',
      ],
      'retries' => '3',
      'timeout' => [
        'http-request 10s',
        'queue 1m',
        'connect 10s',
        'client 1m',
        'server 1m',
        'check 10s',
      ],
      'maxconn' => '8000',
    }
  }

  contain haproxy

  if $_use_native_acme {
    concat::fragment { 'haproxy_acme_section':
      target  => $haproxy::config_file,
      order   => '12-acme',
      content => epp('eit_haproxy/acme_section.epp', {
          'contact' => $acme_contact,
          'acme_ca' => $acme_ca,
      }),
    }

    # Ensure native_acme generates crt-list.txt before haproxy.cfg is assembled and validated
    Class['eit_haproxy::native_acme'] -> Concat[$haproxy::config_file]
  }

  $bind_ports = [
    if $https { 443 },
    if $http { 80 },
  ].delete_undef_values

  # Setup firewall rules
  firewall_multi { '100 allow haproxy access':
    dport => $bind_ports,
    proto => 'tcp',
    jump  => 'accept',
  }

  $web_bind_ports = [
    if $https { 443 },
    if $http and !$_use_native_acme { 80 },
  ].delete_undef_values

  # Setup binds and required haproxy rule
  $binds = functions::array_to_hash($web_bind_ports.map |$port| {
      $_ssl = if $port == 443 and $mode == 'http' {
        if $_use_native_acme {
          # Per-domain certs and their ACME bindings live in the crt-list,
          # generated by eit_haproxy::native_acme.
          'ssl crt-list /etc/haproxy/crt-list.txt alpn h2,http/1.1 strict-sni'
        } else {
          [
            'ssl',
            if $use_lets_encrypt {
              'crt /etc/ssl/private/letsencrypt'
            },
            'crt /etc/ssl/private/static-certs/combined',
          ].delete_undef_values.join(' ')
        }
      }

      $listen_on.map |$listen| {
        Hash([
            "${listen}:${port}", $_ssl,
        ])
      }
  })

  if $domains.size {
    # Required Headers
    # If any domains hash map has set force_https to false
    # then we need to add allow_http acl to allow direct http hits
    # as well otherwise haproxy will redirect all traffic to https
    # We use pick() here to robustly check for explicitly or implicitly allowed HTTP traffic.
    $_allow_http_acl = false in $domains.map |$x, $opts| {
      pick($opts['force_https'], false)
    }.flatten

    $frontend_headers = [
      { 'http-request add-header'  => 'X-Forwarded-Proto https if { ssl_fc }' },
      { 'http-request set-header'  => 'X-Forwarded-Port %[dst_port]' },
      if $use_hsts {
        { 'http-response set-header' => 'Strict-Transport-Security include_subdomains;\ preload;\ max-age=31536000; if { ssl_fc }' }
      },
      { 'http-request redirect scheme https if !{ ssl_fc }' => [
          if $https and $use_lets_encrypt and !$_use_native_acme { '!is_letsencrypt' },
          if $_allow_http_acl { '!allow_http' },
        ].delete_undef_values.join(' '),
      }
    ].delete_undef_values

    # Setup the Mapfile.
    $domains_with_backend = $domains.map | $x, $opts | {
      $all_domains = $opts['domains']
      $domain_backend = regsubst($x, /\./, '_', 'G')
      $all_domains.map |$domain| {
        "${domain} ${domain_backend}"
      }
    }.flatten.delete_undef_values.sort

    $alldomains = flatten($domains.map |$x, $opts| {
        $opts['domains']
    })

    $public_ips = lookup('common::system::publicips', Array, undef, [])

    if $use_lets_encrypt and !$_use_native_acme {
      sort_domains_on_tld($alldomains, $public_ips).each |$cn, $san| {
        profile::system::certs::letsencrypt::domain { $cn:
          domains             => $san,
          deploy_hook_command => '/opt/obmondo/bin/letsencrypt_deploy_hook.sh',
          cert_host           => '0.0.0.0',
        }
      }
    }

    if $_use_native_acme {
      # Add Native ACME Monitoring which will loop and directly call monitor::domains
      sort_domains_on_tld($alldomains, $public_ips, true).each |$cn, $san| {
        if $cn == 'rejected_domains' {
          if $san.size > 0 {
            notify { "These domains got rejected because its not pointing to correct server = ${san}": }
            file { '/etc/puppetlabs/facter/facts.d/obmondo_certs_rejected.json':
              ensure  => file,
              mode    => '0644',
              content => stdlib::to_json({
                  'rejected_domains' => $san,
              }),
              noop    => false,
            }
          }
        } else {
          # Monitor the CN, since SAN are part of same cert, so expiry would be same ofcourse :)
          monitor::domains { $cn:
            enable      => true,
            expiry_days => 7,
          }
        }
      }
    }

    # Collect all domains that allow HTTP traffic to be written to a map file.
    # This prevents HAProxy 3.2 from failing to parse multiple repeating ACL definitions.
    $allow_http_domains = $domains.values.filter |$_domain_opts| {
      # remove all entries that do force HTTPS
      !pick($_domain_opts.dig('force_https'), false)
    }.map |$_domain_opts| {
      $_domain_opts['domains']
    }.flatten.sort

    if $_allow_http_acl {
      # Define the allow_http ACL centrally using the map file to ensure HAProxy 3.2 compatibility.
      $http_only_domains_options = [
        { 'acl allow_http' => 'hdr(host),lower -f /etc/haproxy/allow_http_domains.map' },
      ]
    } else {
      $http_only_domains_options = []
    }

    if $https and $use_lets_encrypt and !$_use_native_acme {
      # letsencrypt backend
      haproxy::backend { 'letsencrypt':
        mode             => 'http',
        options          => {
          'server letsencrypt_0' => '127.0.0.1:63480',
        },
        collect_exported => false,
      }
    }

    if $mode == 'http' {
      # Frontend
      # NOTE: This class can only setup one frontend for all domains.
      # A seperate backend is created for every domain.

      $prioritized_ips = 'DK.txt'

      $static_exts = '.woff2 .woff .ttf .mp4 .gif .ico .png .jpg .css .js .html .pdf'

      file { '/etc/haproxy/iplists':
        ensure  => directory,
        mode    => '0755',
        recurse => true,
        source  => 'puppet:///modules/eit_haproxy/iplists',
      }

      $ddos_protection_options = [
        # Define a stick table with key = IPv6 address (IPv4 will be translated automatically)
        # and val = number of HTTP requests made in 10s.
        { 'stick-table'   => 'type ipv6 size 100k expire 10s store http_req_rate(10s)' },
        # ACL which is true for URLs that point to static files.
        { 'acl'  => "is_static_content path_end ${static_exts}" },
        # Keep track of all requests in sticky counter 0 of the above table.
        { 'http-request'  => 'track-sc0 src if !is_static_content' },
        # ACL which is true if source IP belongs to the priority list.
        { 'acl'  => "is_priority src -f /etc/haproxy/iplists/${prioritized_ips}" },
        # ACLs which return true if source IP crosses their rate limit,
        # measured against sticky counter 0 of above table.
        { 'acl'  => 'priority_rl_reached sc_http_req_rate(0) gt 600' },
        { 'acl'  => 'ww_rl_reached sc_http_req_rate(0) gt 250' },
        # If source is in the prioritized ip range, then follow the prioritized rate limit.
        { 'http-request'  => 'deny deny_status 429 if is_priority priority_rl_reached' },
        # If source is not from a prioritized ip (rest of the world) then follow the worldwide rate limit.
        { 'http-request'  => 'deny deny_status 429 if !is_priority ww_rl_reached' },
      ]

      $_bearer_auth = $domains.any |$_domain, $_opts| { $_opts['bearer_tokens'] =~ NotUndef }

      # Stock HAProxy on Ubuntu 22.04 and RHEL 9 is 2.4, which has no http_auth_bearer
      if $_bearer_auth {
        $facts.dig('haproxy_version').then |$_installed| {
          if versioncmp($_installed, '2.6') < 0 {
            fail("bearer_tokens needs HAProxy 2.6 or newer, but ${_installed} is installed. Raise role::web::haproxy::version or remove bearer_tokens.")
          }
        }
      }

      haproxy::frontend { 'web':
        mode    => $mode,
        bind    => $binds,
        options => [
          { 'option' => "${mode}log" },
          # Capture slot 0 holds the client name a bearer_tokens backend matched, for the log
          if $_bearer_auth {
            { 'declare capture' => 'request len 32' }
          },
          if $https and $use_lets_encrypt and !$_use_native_acme {
            { 'acl is_letsencrypt' => 'path_beg /.well-known/acme-challenge/' }
          },
          $http_only_domains_options,
          $frontend_headers,
          if $ddos_protection {
            $ddos_protection_options
          },
          if $https and $use_lets_encrypt and !$_use_native_acme {
            [{ 'use_backend letsencrypt' => 'if is_letsencrypt' }]
          },
          [{ 'use_backend' => '%[req.hdr(host),lower,map(/etc/haproxy/domains-to-backends.map)]' }]
        ].delete_undef_values.flatten,
      }

      if $_use_native_acme {
        haproxy::frontend { 'acme':
          mode    => 'http',
          bind    => functions::array_to_hash($listen_on.map |$listen| {
              Hash(["${listen}:80", []])
          }),
          options => [
            if $ddos_protection {
              $ddos_protection_options
            },
            $http_only_domains_options,
            { 'http-request' => 'return status 200 content-type text/plain lf-string "%[path,field(-1,/)].%[path,field(-1,/),map(virt@acme)]\n" if { path_beg \'/.well-known/acme-challenge/\' }' },

            # Explicitly include 'if' before the condition, as required by HAProxy 3.2 parser.
            { 'http-request' => [
                'redirect scheme https',
                if $_allow_http_acl { 'if !allow_http' },
              ].delete_undef_values.join(' '),
            },
            if $_allow_http_acl {
              { 'use_backend' => '%[req.hdr(host),lower,map(/etc/haproxy/domains-to-backends.map)] if allow_http' }
            }
          ].delete_undef_values.flatten,
        }
      }

      haproxy::mapfile { 'domains-to-backends':
        ensure   => 'present',
        mappings => $domains_with_backend,
      }

      if $_allow_http_acl {
        # Generate the map file consumed by the allow_http ACL.
        haproxy::mapfile { 'allow_http_domains':
          ensure   => 'present',
          mappings => $allow_http_domains,
        }
      }

      $domains.each | $domain, $opts | {
        $domain_backend = regsubst($domain, /\./, '_', 'G')
        $extra_options = pick($opts['extra_opts'], 'check')
        $_bearer_tokens = pick($opts['bearer_tokens'], {})
        $_tokens_map = "/etc/haproxy/bearer-tokens-${domain_backend}.map"

        unless $_bearer_tokens.empty {
          $_token_lines = $_bearer_tokens.keys.sort.map |$_client| {
            "${_bearer_tokens[$_client]} ${_client}\n"
          }

          # Sensitive keeps the tokens out of Puppet reports and diffs
          file { $_tokens_map:
            ensure  => file,
            owner   => 'root',
            group   => 'root',
            mode    => '0600',
            content => Sensitive($_token_lines.join),
            before  => Concat[$haproxy::config_file],
            notify  => Service['haproxy'],
          }
        }

        $_bearer_options = $_bearer_tokens.empty ? {
          true  => [],
          false => [
            { 'http-request' => "set-var(txn.bearer_client) http_auth_bearer,map(${_tokens_map})" },
            { 'http-request' => [
                'return status 401 content-type application/json',
                'string \'{"error":{"message":"missing or invalid API token"}}\'',
                'hdr WWW-Authenticate Bearer unless { var(txn.bearer_client) -m found }',
              ].join(' '),
            },
            { 'http-request' => 'capture var(txn.bearer_client) id 0' },
            { 'http-request' => 'set-header X-Authenticated-Client %[var(txn.bearer_client)]' },
          ],
        }

        # Setup the Backend
        haproxy::backend { $domain_backend:
          mode             => $mode,
          options          => $_bearer_options + $opts['servers'].map |$index, $endpoint| {
            { "server ${domain_backend}_${index}" => "${endpoint} ${extra_options}" }
          },
          collect_exported => false,
        }
      }
    }
  }

  # Haproxy Monitoring
  contain eit_haproxy::monitoring

  $listens.each |$key, $value| {
    $_servers = $value['servers'].map |$server| {
      "${key} ${server} check"
    }

    $_bind_options = $value['bind_options'].empty ? {
      true  => [],
      false => $value['bind_options'],
    }

    $bind = $value['binds'].reduce({}) |$acc, $x| {
      if $value['force_https'] {
        $acc + {
          $x => [],
        } + {
          "${x} ${value['bind_options'].join(' ')}" => [],
        }
      } else {
        $acc + {
          $x => $value['bind_options'],
        }
      }
    }

    # Only emit the redirect when asked: an undef value still renders a bare
    # 'http-request redirect' line, which HAProxy rejects as a fatal error.
    $_redirect_options = if $value['force_https'] {
      { 'http-request redirect' => 'scheme https code 301 unless { ssl_fc }' }
    } else {
      {}
    }

    haproxy::listen { $key:
      mode             => $mode,
      bind             => $bind,
      options          => {
        'option'  => 'tcplog',
        'balance' => 'roundrobin',
      } + $_redirect_options + {
        'server'  => $_servers,
        'timeout' => 'server 10m',
      },
      collect_exported => false,
    }
  }
}
