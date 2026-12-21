# Wazuh agent

LinuxAid can install the [Wazuh](https://wazuh.com) agent on your servers and enrol it with your Wazuh manager. Wazuh then tracks each server's CIS checks, known CVEs, changed files and security logs. It is off by default, and servers without systemd are skipped.

## Before you start

- **A Wazuh 5 manager** that the server can reach on TCP port 1517. Wazuh only supports an agent with [a manager of the same version or later](https://documentation.wazuh.com/current/installation-guide/wazuh-agent/wazuh-agent-package-linux.html).
- **The `wazuh-agent` package** in the Obmondo package repository.
- **An enrollment token** from the Wazuh dashboard, or from [the manager's command line](https://documentation.wazuh.com/current/user-manual/reference/tools/enrollment-tokens.html). It holds the manager's CA fingerprint, so there is no certificate to copy. One token can enrol all your servers. By default, a token from the dashboard's wizard lasts one day and one from the command line 30 days.

## Turn it on

1. [Encrypt the token](./eyaml.md):

   ```sh
   echo "<token>" | ./bin/eyaml.sh
   ```

2. Add it to hiera, with the manager's address that the token was created for:

   ```yaml
   common::monitor::wazuh::enable: true
   common::monitor::wazuh::manager: wazuh.example.com
   common::monitor::wazuh::enrollment_token: ENC[PKCS7,...]
   ```

The next Puppet run installs the agent and starts the `wazuh-agent` systemd service, which enrols the agent under the server's certname on its first start. A server that enrols after the token has expired needs a new one.

The token sits in a file that only root can read, and the service empties that file as soon as it has started. The token is never passed as an argument or an environment variable, so it doesn't show up in `ps` or `pstree`.

LinuxAid writes the agent's whole `ossec.conf`, so changes made by hand are lost. It follows Wazuh's default config, with active response turned off, so the manager can't run scripts on your servers.

These resources follow `common::monitor::noop_value`, so they also apply on servers with a subscription that run in noop. Any other server in noop also needs `common::monitor::wazuh::noop_value: false`.

## Groups

Agents can join [agent groups](https://documentation.wazuh.com/current/user-manual/agent/agent-management/grouping-agents.html) when they enrol, for example one for the customer and one for the kind of server. Groups let you filter the Wazuh dashboard, give a group its own settings, and limit who sees which agents.

```yaml
common::monitor::wazuh::groups: ['acme', 'webservers']
```

Each group must exist on the manager before an agent enrols into it, or the manager refuses the enrolment. Create it in the Wazuh dashboard under **Agents management > Groups**, or with `POST /groups` on the Wazuh API.

The groups only take effect when the agent enrols. To move an agent that is already enrolled, change its groups in the dashboard or with `PUT /agents/group` on the API.

## Check it

```sh
systemctl status wazuh-agent
```

The `wazuh_agent_enrolled` fact is `true` once the agent has its key, and the server shows up in the Wazuh dashboard under its certname. If enrolment fails, the service doesn't start, and `journalctl -u wazuh-agent` shows why.

## Upgrade it

The version is pinned, so patching leaves the agent alone. Upgrade the manager first, then set `common::monitor::wazuh::version` to the same version.
