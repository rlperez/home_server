{
  description = "Homelab Ansible environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems = nixpkgs.lib.genAttrs systems;

    in {
      devShells = forAllSystems (system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
        in {
          default = pkgs.mkShell {
            packages = with pkgs; [
              age
              ansible
              ansible-lint
              fluxcd
              flux9s
              kubeconform
              kubectl
              kubernetes-helm
              kustomize
              k9s
              (python3.withPackages (ps: with ps; [
                kubernetes
                pyyaml
              ]))
              sops
            ];
            shellHook = ''
              echo "Infrastructure shell"
              echo "  Age:          $(age --version)"
              echo "  Ansible:      v$(ansible --version | awk 'NR==1 {gsub(/[\[\]]/, "", $3); print $3}')"
              echo "  Ansible Lint: v$(ansible-lint --version | awk '{ print $2}')"
              echo "  Flux:         v$(flux --version | awk '{print $3}')"
              echo "  Flux9s:       v$(flux9s --version | awk '{print $2}')"
              echo "  Helm:         $(helm version --short | cut -d+ -f1)"
              echo "  Kubeconform:  $(kubeconform -v)"
              echo "  Kubectl:      $(kubectl version --client -o yaml 2>/dev/null | awk '/gitVersion:/ {print $2; exit}')"
              echo "  Kustomize:    $(kustomize version)"
              echo "  K9s:          v$(k9s version -s | awk '/Version/ {print $2}')"
              echo "  Sops:         v$(sops --version | awk 'NR==1 {print $2}')"

              if [ -z "''${CI:-}" ]; then
                export KUBECONFIG="/home/$USER/.kube/config"
                export SOPS_AGE_KEY_FILE="/home/$USER/.config/sops/age/keys.txt"

                if command -v ss >/dev/null 2>&1 && ! ss -tln | grep -q ':5432 '; then
                  echo "Forwarding ports"
                  echo "  Postgres: 5432"
                  kubectl port-forward -n postgres svc/postgres 5432:5432 >/dev/null 2>&1 &
                  PG_PF_PID=$!
                  trap 'kill "$PG_PF_PID" 2>/dev/null || true' EXIT
                fi

                if [ -t 0 ] && command -v fish >/dev/null 2>&1; then
                  fish
                fi
              fi
            '';
          };
        });
    };
}
