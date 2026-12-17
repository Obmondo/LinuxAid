# wazuh_agent_enrolled is true once the Wazuh agent has a key from its manager,
# and absent on servers without the agent. The package ships client.keys empty.
Facter.add('wazuh_agent_enrolled') do
  confine kernel: 'Linux'

  setcode do
    keys = '/var/ossec/etc/client.keys'
    File.size(keys).positive? if File.exist?(keys)
  end
end
