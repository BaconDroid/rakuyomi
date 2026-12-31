{ lib, stdenv
, fetchurl
, makeWrapper
, fetchFromGitHub
, dpkg
, glib
, gnutar
, gtk3-x11
, luajit
, sdcv
, libGL
, libxkbcommon
, wayland
, xorg
, plugins ? [] }:
let
  linuxSrc = version: if stdenv.isAarch64 then fetchurl {
    url = "https://github.com/koreader/koreader/releases/download/v${version}/koreader_${version}-1_arm64.deb";
    hash = "sha256-4ulpMXYcICQ5/9Q0GGn9lkbW0ntzIfUHQ5woTAhyXLU=";
  } else fetchurl {
    url = "https://github.com/koreader/koreader/releases/download/v${version}/koreader_${version}-1_amd64.deb";
    hash = "sha256-OhBu3oj9IqNmK5ngCkXvucVQq5aJohObgENtjdDcQcE=";
  };

  luajit_lua52 = luajit.override { enable52Compat = true; };
in
stdenv.mkDerivation rec {
  pname = "koreader";
  version = "2026.03";

  src = linuxSrc version;

  src_repo = fetchFromGitHub {
    repo = "koreader";
    owner = "koreader";
    rev = "v${version}";
    fetchSubmodules = true;
    sha256 = "sha256-KWpWlFoBEAhVDuRTiF7yj1wlKLzYmvcngI9iWqsDuQY=";
  };

  sourceRoot = ".";
  nativeBuildInputs = [ makeWrapper dpkg ];

  buildInputs = [
    glib
    gnutar
    gtk3-x11
    luajit_lua52
    sdcv
  ];

  unpackCmd = "dpkg-deb -x ${src} .";

  dontConfigure = true;
  dontBuild = true;

  installPhase = let
    copyFiles = ''
      cp -R usr/* $out/
    '';

    koreaderFolder = "$out/lib/koreader";

    wrapBinary = ''
      wrapProgram $out/bin/koreader --prefix LD_LIBRARY_PATH : ${
        lib.makeLibraryPath ([
          gtk3-x11
          glib
          stdenv.cc.cc
          # Loaded at runtime by the SDL3 that KOReader ships with.
          libGL
          libxkbcommon
          wayland
        ] ++ (with xorg; [
          libX11
          libXcursor
          libXext
          libXfixes
          libXi
          libXrandr
          libXScrnSaver
        ]))
      }:${koreaderFolder}/libs
    '';

    installPlugins = lib.strings.concatMapStringsSep
      "\n"
      (plugin: "cp -R ${plugin} ${koreaderFolder}/plugins/${plugin.name}.koplugin")
      plugins;
  in ''
    set -v
    runHook preInstall
    mkdir -p $out
    ${copyFiles}
    ln -sf ${luajit_lua52}/bin/luajit ${koreaderFolder}/luajit
    ln -sf ${sdcv}/bin/sdcv ${koreaderFolder}/sdcv
    ln -sf ${gnutar}/bin/tar ${koreaderFolder}/tar
    find ${src_repo}/resources/fonts -type d -execdir cp -r '{}' ${koreaderFolder}/fonts \;
    find $out -xtype l -print -delete
    ${wrapBinary}
    ${installPlugins}
    runHook postInstall
  '';

  meta = with lib; {
    homepage = "https://github.com/koreader/koreader";
    description =
      "An ebook reader application supporting PDF, DjVu, EPUB, FB2 and many more formats, running on Cervantes, Kindle, Kobo, PocketBook and Android devices";
    mainProgram = "koreader";
    sourceProvenance = with sourceTypes; [ binaryNativeCode ];
    platforms = [ "aarch64-linux" "x86_64-linux" ];
    license = licenses.agpl3Only;
    maintainers = with maintainers; [ contrun neonfuz ];
  };
}
