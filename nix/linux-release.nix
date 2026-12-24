# The AppImage, the DEB and the RPM of cip113-cli, from the shared packaging: the
# DEB and the RPM install the whole closure under /opt/cip113-cli, writable by
# root alone, and put `cip113-cli` in /usr/bin.
{ pkgs
, system
, packageVersion
, artifactVersion ? packageVersion
, package
, bundlers
, dev-assets
}:

# The executable is wrapped so that it carries a CA store inside its own
# closure: the Haskell TLS stack reads the host's /etc/ssl/certs, which is not
# there, or has no usable files, on some machines. `--set-default` keeps a value
# the person has already exported.
let
  packageWithCa = pkgs.symlinkJoin {
    name = "cip113-cli-${packageVersion}-with-ca";
    meta.mainProgram = "cip113-cli";
    paths = [ package ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      for prog in $out/bin/*; do
        if [ -L "$prog" ]; then
          target=$(readlink -f "$prog")
          rm "$prog"
          makeWrapper "$target" "$prog" \
            --set-default SSL_CERT_FILE \
              ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt \
            --set-default SYSTEM_CERTIFICATE_PATH \
              ${pkgs.cacert}/etc/ssl/certs
        fi
      done
    '';
  };

  bundle = dev-assets.lib.mkLinuxBundle {
    inherit pkgs system bundlers artifactVersion;
    executableName = "cip113-cli";
    version = packageVersion;
    package = packageWithCa;
  };
  base = "cip113-cli-${artifactVersion}-${system}";
in
pkgs.runCommand
  "${base}-artifacts"
  {
    nativeBuildInputs = [ pkgs.coreutils ];
    passthru = { inherit packageWithCa; };
  } ''
  mkdir -p "$out"

  cp ${bundle}/${base}.{deb,rpm,AppImage} "$out/"
  # the AppImage under the second name releases have always had
  cp "$out/${base}.AppImage" "$out/cip113-cli.AppImage"

  (cd "$out" && sha256sum * > SHA256SUMS)
''
