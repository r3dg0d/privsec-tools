# Home Manager module for the PrivSec toolkit.
#
#   imports = [ privsec-tools.homeManagerModules.default ];
#   programs.privsec.enable = true;
#
# Installs the chosen CLI tools, the `privsec` command and — optionally —
# their iNiR (Quickshell) widgets plus the Control Center. Each widget is
# pinned to the absolute store path of its tool, so it never picks up a
# different binary from PATH. Nothing here runs a tool, starts a service or
# needs root; mullvadctl still needs the Mullvad app/daemon installed system-wide.
self:
{ config, lib, pkgs, ... }:
let
  cfg = config.programs.privsec;
  inherit (lib) mkOption mkEnableOption mkIf types;
  system = pkgs.stdenv.hostPlatform.system;
  flakePkgs = self.packages.${system};

  catalog = {
    vpn = { exe = "mullvadctl"; widget = "privsec-vpn"; title = "Mullvad VPN"; icon = "network-vpn"; };
    dns = { exe = "dnscheck"; widget = "privsec-dns"; title = "DNS"; icon = "network-server"; };
    net = { exe = "netidentity"; widget = "privsec-net"; title = "Network identity"; icon = "network-wired"; };
    mac = { exe = "macrandom"; widget = "privsec-mac"; title = "MAC addresses"; icon = "network-wireless"; };
    browser = { exe = "browserprivacy"; widget = "privsec-browser"; title = "Browser privacy"; icon = "web-browser"; };
    shred = { exe = "fileshred"; widget = "privsec-shred"; title = "Secure delete"; icon = "edit-delete"; };
    meta = { exe = "metaclean"; widget = "privsec-meta"; title = "Metadata studio"; icon = "image-x-generic"; };
    opsec = { exe = "opsec-check"; widget = "privsec-opsec"; title = "OPSEC audit"; icon = "security-high"; };
    character = { exe = "fakeperson"; widget = "privsec-character"; title = "Character Studio"; icon = "user-identity"; };
    voice = { exe = "aivoice"; widget = "privsec-voice"; title = "AI Voice Studio"; icon = "audio-input-microphone"; };
  };

  toolPackage = short: cfg.toolPackages.${catalog.${short}.exe};

  # A widget folder with the shared ui/ library and its @placeholder@
  # replaced by an absolute path.
  configuredWidget = name: placeholder: target:
    pkgs.runCommand "${name}-configured" { } ''
      cp -r ${flakePkgs."${name}-widget"}/share/inir/widgets/${name} "$out"
      chmod -R u+w "$out"
      grep -l '@${placeholder}@' "$out"/*.qml > files
      [ -s files ] || { echo "no @${placeholder}@ in ${name}" >&2; exit 1; }
      while read -r f; do
        substituteInPlace "$f" --replace-fail '@${placeholder}@' '${target}'
      done < files
    '';

  toolWidgets = lib.listToAttrs (map (short:
    let c = catalog.${short}; in {
      name = "inir/widgets/${c.widget}";
      value.source = configuredWidget c.widget c.exe "${toolPackage short}/bin/${c.exe}";
    }) cfg.tools);

  centerWidget = {
    "inir/widgets/privsec-center".source =
      configuredWidget "privsec-center" "privsec" "${cfg.package}/bin/privsec";
  };
in
{
  options.programs.privsec = {
    enable = mkEnableOption "the PrivSec privacy toolkit";

    tools = mkOption {
      type = types.listOf (types.enum (lib.attrNames catalog));
      default = lib.attrNames catalog;
      example = [ "dns" "net" "opsec" ];
      description = "Which tools to install (short names: ${lib.concatStringsSep ", " (lib.attrNames catalog)}).";
    };

    widgets.enable = mkOption {
      type = types.bool;
      default = true;
      description = "Install an iNiR widget for each selected tool, plus the Control Center, into ~/.config/inir/widgets.";
    };

    desktopEntries = mkOption {
      type = types.bool;
      default = true;
      description = "Add application-menu entries that open the Control Center and each tool's panel.";
    };

    package = mkOption {
      type = types.package;
      default = flakePkgs.privsec;
      defaultText = lib.literalExpression "privsec-tools.packages.\${system}.privsec";
      description = "The `privsec` command.";
    };

    toolPackages = mkOption {
      type = types.attrsOf types.package;
      default = lib.genAttrs (map (s: catalog.${s}.exe) (lib.attrNames catalog)) (exe: flakePkgs.${exe});
      defaultText = lib.literalExpression "the packages from the privsec-tools flake";
      description = "Package used for each tool, keyed by executable name.";
    };
  };

  config = mkIf cfg.enable {
    home.packages = [ cfg.package ] ++ map toolPackage cfg.tools;

    xdg.configFile = mkIf cfg.widgets.enable (toolWidgets // centerWidget);

    xdg.desktopEntries = mkIf (cfg.widgets.enable && cfg.desktopEntries) ({
      privsec-center = {
        name = "PrivSec Control Center";
        exec = "privsec open center";
        icon = "security-high";
        categories = [ "System" "Security" ];
      };
    } // lib.listToAttrs (map (short:
      let c = catalog.${short}; in {
        name = c.widget;
        value = {
          name = "PrivSec: ${c.title}";
          exec = "privsec open ${short}";
          icon = c.icon;
          categories = [ "System" "Security" ];
        };
      }) cfg.tools));
  };
}
