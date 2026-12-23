# Example nb-nix configuration. Evaluate with
#   nix build .#example-desired   (or lib.evalConfig in your own flake)
{config, ...}: let
  nb = config.netbird;
in {
  netbird = {
    server = "https://netbird.example.com";
    prune.policies = true;

    account.settings = {
      dns_domain = "mesh.example";
      peer_login_expiration_enabled = true;
      peer_login_expiration = 86400;
      ipv6_enabled_groups = ["All"];
    };

    groups = {
      admins = {};
      servers.name = "Servers";
    };

    posture_checks.recent-client = {
      description = "NetBird 0.60 or newer";
      checks.nb_version_check.min_version = "0.60.0";
    };

    dns_zones.office = {
      domain = "office.example.com";
      enable_search_domain = false;
      distribution_groups = [nb.groups.admins.name];
      records."wiki.office.example.com" = {
        type = "A";
        content = "192.168.1.10";
        ttl = 300;
      };
    };

    networks.home = {
      description = "Home LAN";
      resources.lan = {
        address = "192.168.1.0/24";
        groups = [nb.groups.servers.name];
      };
      routers.gateway = {
        peer = "gateway";
        metric = 9999;
        masquerade = true;
      };
    };

    nameserver_groups.quad9 = {
      description = "";
      nameservers = [
        {
          ip = "9.9.9.9";
          ns_type = "udp";
          port = 53;
        }
      ];
      groups = ["All"];
      primary = true;
      domains = [];
      search_domains_enabled = false;
    };

    policies.admin-ssh = {
      source_posture_checks = [nb.posture_checks.recent-client.name];
      rules = [
        {
          name = "admin-ssh";
          action = "accept";
          protocol = "tcp";
          ports = ["22"];
          bidirectional = false;
          sources = [nb.groups.admins.name];
          destinations = [nb.groups.servers.name];
        }
      ];
    };

    setup_keys.servers = {
      type = "reusable";
      expires_in = 0;
      usage_limit = 0;
      auto_groups = [nb.groups.servers.name];
      sink = {
        command = ["sops" "set" "--value-stdin" "secrets.yaml" ''["netbird"]["setup-key"]''];
        format = "json";
      };
    };

    # The secret is sent when the provider is created, or with `plan --rotate identity_providers/pocket-id`.
    identity_providers.pocket-id = {
      type = "pocketid";
      issuer = "https://id.example.com";
      client_id = "netbird";
      client_secret_file = "/run/secrets/netbird-client-secret";
    };

    proxy_domains."apps.example.com".target_cluster = "proxy.example.com";
    proxy_tokens.edge.sink.command = ["sops" "set" "--value-stdin" "secrets.yaml" ''["netbird"]["proxy-token"]''];

    services.grafana = {
      domain = "grafana.proxy.example.com";
      targets = [
        {
          target_id = "gateway";
          target_type = "peer";
          protocol = "http";
          port = 3000;
        }
      ];
      auth.password_auth = {
        enabled = true;
        password_file = "/run/secrets/grafana-proxy-password";
      };
      access_restrictions.crowdsec_mode = "enforce";
    };

    service_users.nb-nix = {
      role = "admin";
      tokens.main = {
        expires_in = 365;
        renew_before_days = 30;
        sink.command = ["sops" "set" "--value-stdin" "secrets.yaml" ''["netbird"]["api-token"]''];
      };
    };

    users.alice = {
      id = "CiRhbGljZQ"; # NetBird user ID, from `nb-nix import`
      role = "user";
      auto_groups = [nb.groups.admins.name];
    };

    peers.gateway = {
      ip = "100.80.0.1";
      ssh_enabled = true;
    };
  };
}
