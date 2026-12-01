{ ... }:
let
  identity = import ../../host/identity.nix;
in
{
  flake.modules.nixos.open-ssh =
    { ... }:

    {
      # Enable the OpenSSH daemon.
      services.openssh = {
        enable = true;
        settings = {
          PasswordAuthentication = true;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = "no";
          AllowUsers = [ identity.username ];
        };
      };
      users.users.${identity.username} = {
        openssh.authorizedKeys.keys = [
          "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAACAQDyBDguHehywc+nsfT7IknZEtcvdreCpcDZUfBrJqhX/n3WW5ZOrbzENt9V6nXliJ5m8yTnAt0A3ATqKb16ig23QJ42BOwBavl8nYFf4yFM0wlA7rJLUUkSdJ3/FOidqpBxmwqf1s6KCP78L6A9FKwE9mAIyXY5WPFroykuRnO7WOyKpCa8TYR6YxFvIAJYq7XkuOr+mazK4+IwoUgQpz4/yJDyGbRO+DjV42ExR0zRSinySKSxGhjwO1CYc2OZt2MgqJ4xvsLkNgTnLRoZ4uOabZaxcX1HFSTZgnjE72dRxxGGK5Mwr648O2epVcbBeol0mndUh/qOFThO0Qd0oMnG6x6I9KQGAPoaNqXFocGQ6TCR6b4YllCP0pl9UBq8oUuj85ZzfKwKEsLrhxOA43JKZqTlPwtjHncnpX5fM8vSajZbbCP8YQrkx9nNhAAQiV9njSWBNxwHtGSBUYbmxlOLE2+huCDZjIHjbEyTB0JCSwakJNUHbJ6XQCqbZyR36GCYnYAS3fg6JCjDohOqHQcHJt1DUh69xx5UmA9jaXbEHszaIPyoE6Rw4dWROinnregFuqzY3RYQq3GN6uo8JFTygxO1RYKmFpDi/uX+bYwYsOj11sjoBA3UHy54n2/O9aqpWij2aRZJYJf2/a3BVI63rnRbCVXnr9hMJU20RgHirw== 15282219250@163.com"
        ];
      };
    };
}
