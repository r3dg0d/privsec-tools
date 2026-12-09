{
  description = "privsec-tools — Nix package set / directory for the PRIV/SEC CLI toolkit";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    macrandom.url = "github:r3dg0d/macrandom";
    mullvadctl.url = "github:r3dg0d/mullvadctl";
    dnscheck.url = "github:r3dg0d/dnscheck";
    netidentity.url = "github:r3dg0d/netidentity";
    fileshred.url = "github:r3dg0d/fileshred";
    metaclean.url = "github:r3dg0d/metaclean";
    browserprivacy.url = "github:r3dg0d/browserprivacy";
    opsec-check.url = "github:r3dg0d/opsec-check";
  };

  outputs = { self, nixpkgs, ... }@inputs:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system);
      toolNames = [
        "macrandom" "mullvadctl" "dnscheck" "netidentity"
        "fileshred" "metaclean" "browserprivacy" "opsec-check"
      ];
      toolPackages = system: nixpkgs.lib.genAttrs toolNames
        (name: inputs.${name}.packages.${system}.default);
    in {
      packages = forAllSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in toolPackages system // {
          # The default remains documentation; tools are selected explicitly.
          default = pkgs.writeTextDir "share/doc/privsec-tools/README.md" (builtins.readFile ./README.md);
          # iNiR widget folders with the shared ui/ library bundled in.
          # Install by linking share/inir/widgets/<name> into ~/.config/inir/widgets.
        } // nixpkgs.lib.listToAttrs (map (w: {
          name = "${w}-widget";
          value = pkgs.runCommand "${w}-widget" { } ''
            bash ${./quickshell}/assemble.sh ${w} "$out/share/inir/widgets/${w}" > /dev/null
          '';
        }) [ "privsec-vpn" "privsec-dns" "privsec-net" "privsec-mac" "privsec-browser" "privsec-shred" "privsec-meta" "privsec-opsec" ]) // {
        });

      apps = forAllSystems (system: nixpkgs.lib.genAttrs toolNames (name: {
        type = "app";
        program = "${self.packages.${system}.${name}}/bin/${name}";
      }));

      checks = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          tools = toolPackages system;
        in tools // {
          readme = self.packages.${system}.default;
          # The shared report envelope and its example must stay valid.
          report-schema = pkgs.runCommand "privsec-report-schema-v1"
            { nativeBuildInputs = [ pkgs.check-jsonschema ]; } ''
              check-jsonschema --check-metaschema ${./docs/schema/privsec-report-v1.schema.json}
              check-jsonschema --schemafile ${./docs/schema/privsec-report-v1.schema.json} \
                ${./docs/schema/examples/report-v1.json}
              touch "$out"
            '';
          # Every shared QML component must compile and instantiate.
          qml-components = pkgs.runCommand "privsec-ui-components"
            {
              nativeBuildInputs = [ pkgs.quickshell pkgs.coreutils pkgs.gnugrep ];
              FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.material-symbols ]; };
            } ''
              export HOME=$TMPDIR XDG_RUNTIME_DIR=$TMPDIR
              cp -r ${./quickshell} qs && chmod -R u+w qs
              cd qs
              bash ./run-qml-test.sh test-load.qml 60
              bash ./run-qml-test.sh test-job.qml 60
              PATH=${pkgs.lib.makeBinPath [ pkgs.coreutils pkgs.gnused pkgs.bash ]}:$PATH \
                bash ./tests/run-all-widgets.sh
              touch "$out"
            '';
          cli-smoke = pkgs.runCommand "privsec-tools-cli-smoke" { } ''
            ${nixpkgs.lib.concatMapStringsSep "\n" (name: "${tools.${name}}/bin/${name} --help > /dev/null") toolNames}
            touch "$out"
          '';
        });
    };
}
