{
  description = "privsec-tools — Nix package set / directory for the PRIV/SEC CLI toolkit";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    macrandom.url = "github:r3dg0d/macrandom/v0.2.0";
    mullvadctl.url = "github:r3dg0d/mullvadctl/v0.2.0";
    dnscheck.url = "github:r3dg0d/dnscheck/v0.2.1";
    netidentity.url = "github:r3dg0d/netidentity/v0.2.0";
    fileshred.url = "github:r3dg0d/fileshred/v0.2.0";
    metaclean.url = "github:r3dg0d/metaclean/v0.2.0";
    browserprivacy.url = "github:r3dg0d/browserprivacy/v0.2.0";
    opsec-check.url = "github:r3dg0d/opsec-check/v0.3.1";
    fakeperson.url = "github:r3dg0d/fakeperson/v0.1.1";
    aivoice.url = "github:r3dg0d/aivoice/v0.1.0";
  };

  outputs = { self, nixpkgs, ... }@inputs:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system);
      toolNames = [
        "macrandom" "mullvadctl" "dnscheck" "netidentity"
        "fileshred" "metaclean" "browserprivacy" "opsec-check"
        "fakeperson" "aivoice"
      ];
      toolPackages = system: nixpkgs.lib.genAttrs toolNames
        (name: inputs.${name}.packages.${system}.default);
    in {
      packages = forAllSystems (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in toolPackages system // {
          # The default remains documentation; tools are selected explicitly.
          default = pkgs.writeTextDir "share/doc/privsec-tools/README.md" (builtins.readFile ./README.md);
          # `privsec`: one entry point (list, doctor, status, open, dispatch).
          privsec = pkgs.runCommand "privsec-0.1.0" { meta.mainProgram = "privsec"; } ''
            install -Dm755 ${./cli/privsec.py} "$out/bin/privsec"
            substituteInPlace "$out/bin/privsec" \
              --replace-fail "#!/usr/bin/env python3" "#!${pkgs.python3}/bin/python3 -I"
          '';
          # iNiR widget folders with the shared ui/ library bundled in.
          # Install by linking share/inir/widgets/<name> into ~/.config/inir/widgets.
        } // nixpkgs.lib.listToAttrs (map (w: {
          name = "${w}-widget";
          value = pkgs.runCommand "${w}-widget" { } ''
            bash ${./quickshell}/assemble.sh ${w} "$out/share/inir/widgets/${w}" > /dev/null
          '';
        }) [ "privsec-vpn" "privsec-dns" "privsec-net" "privsec-mac" "privsec-browser" "privsec-shred" "privsec-meta" "privsec-opsec" "privsec-center" "privsec-character" "privsec-voice" ]) // {
        });

      apps = forAllSystems (system: nixpkgs.lib.genAttrs (toolNames ++ [ "privsec" ]) (name: {
        type = "app";
        program = "${self.packages.${system}.${name}}/bin/${name}";
      }));

      # Home Manager: tools, `privsec`, iNiR widgets and the Control Center.
      homeManagerModules.default = import ./nix/home-manager.nix self;
      homeManagerModules.privsec = self.homeManagerModules.default;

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
              nativeBuildInputs = [ pkgs.quickshell pkgs.coreutils pkgs.gnugrep pkgs.python3 ];
              FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.material-symbols ]; };
            } ''
              export HOME=$TMPDIR XDG_RUNTIME_DIR=$TMPDIR
              cp -r ${./quickshell} qs && chmod -R u+w qs
              cd qs
              bash ./run-qml-test.sh test-load.qml 60
              bash ./run-qml-test.sh test-job.qml 60
              PATH=${pkgs.lib.makeBinPath [ pkgs.coreutils pkgs.gnused pkgs.bash pkgs.python3 ]}:$PATH \
                bash ./tests/run-all-widgets.sh
              touch "$out"
            '';
          # Every widget loaded as iNiR loads it; each panel opened over IPC in a headless compositor.
          widget-shells = pkgs.runCommand "privsec-widget-shells"
            {
              nativeBuildInputs = with pkgs; [ quickshell sway-unwrapped jq python3 coreutils gnugrep gnused bash ];
              FONTCONFIG_FILE = pkgs.makeFontsConf { fontDirectories = [ pkgs.material-symbols ]; };
            } ''
              export HOME=$TMPDIR
              cp -r ${./quickshell} qs && chmod -R u+w qs
              patchShebangs qs/tests/fakes
              bash qs/tests/run-shell-test.sh
              touch "$out"
            '';
          # The privsec dispatcher's tests (fakes only) and its doctor report
          # validated against the shared schema.
          privsec-cli = pkgs.runCommand "privsec-cli-tests"
            { nativeBuildInputs = [ pkgs.python3 pkgs.check-jsonschema ]; } ''
              export HOME=$TMPDIR
              cp ${./cli}/*.py . && chmod u+w *.py
              python3 -m unittest -v test_privsec
              set +e
              env -i PATH=/nonexistent XDG_CONFIG_HOME=$TMPDIR/c XDG_DATA_HOME=$TMPDIR/d HOME=$TMPDIR \
                ${self.packages.${system}.privsec}/bin/privsec --json doctor > doctor.json
              [ $? -eq 3 ] || { echo "doctor with no tools must exit 3"; exit 1; }
              set -e
              check-jsonschema --schemafile ${./docs/schema/privsec-report-v1.schema.json} doctor.json
              touch "$out"
            '';
          # The Home Manager module evaluates, and every installed widget has
          # its tool path substituted (no @placeholder@ left).
          hm-module =
            let
              stub = { lib, ... }: {
                options.home.packages = lib.mkOption { type = lib.types.listOf lib.types.package; default = [ ]; };
                options.xdg.configFile = lib.mkOption { type = lib.types.attrsOf (lib.types.submodule { options.source = lib.mkOption { type = lib.types.path; }; }); default = { }; };
                options.xdg.desktopEntries = lib.mkOption { type = lib.types.attrsOf lib.types.attrs; default = { }; };
              };
              eval = nixpkgs.lib.evalModules {
                modules = [ stub self.homeManagerModules.default { programs.privsec.enable = true; } ];
                specialArgs = { inherit pkgs; };
              };
              files = eval.config.xdg.configFile;
            in
            pkgs.runCommand "privsec-hm-module" { } ''
              ${nixpkgs.lib.concatStringsSep "\n" (nixpkgs.lib.mapAttrsToList (n: f: ''
                test -f ${f.source}/widget.json
                if grep -rnE '"@[a-z-]+@"' ${f.source}/*.qml; then echo "unsubstituted placeholder in ${n}"; exit 1; fi
              '') files)}
              test ${toString (builtins.length (builtins.attrNames files))} -eq 11
              test ${toString (builtins.length (builtins.attrNames eval.config.xdg.desktopEntries))} -eq 11
              test ${toString (builtins.length eval.config.home.packages)} -eq 11
              touch "$out"
            '';
          cli-smoke = pkgs.runCommand "privsec-tools-cli-smoke" { } ''
            ${nixpkgs.lib.concatMapStringsSep "\n" (name: "${tools.${name}}/bin/${name} --help > /dev/null") toolNames}
            ${self.packages.${system}.privsec}/bin/privsec --help > /dev/null
            touch "$out"
          '';
        });
    };
}
