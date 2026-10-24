# `idb`, the Python client half of Facebook's iOS Development Bridge
# (https://fbidb.io). nixpkgs has the native half, `idb-companion`, but not
# this one, which is only on PyPI. It is what ios-simulator-mcp drives the
# simulators with (modules/config/claude/mcp-servers.json).
#
# Built from the wheel: it is pure Python, and the sdist would need the
# protobuf/grpc codegen step that the wheel already ran.
final: prev: {
  fb-idb = final.python3Packages.buildPythonApplication rec {
    pname = "fb-idb";
    version = "1.7.3";
    format = "wheel";

    src = final.python3Packages.fetchPypi {
      pname = "fb_idb";
      inherit version format;
      dist = "py3";
      python = "py3";
      hash = "sha256-s5M/qGwkmeRG3C4G8v1HVzfEGkqZ/BeCvzLNcTOyop4=";
    };

    dependencies = with final.python3Packages; [ aiofiles grpclib protobuf ];

    meta = {
      description = "Command-line client for idb-companion, to automate iOS simulators and devices";
      homepage = "https://fbidb.io";
      license = final.lib.licenses.mit;
      mainProgram = "idb";
      platforms = final.lib.platforms.darwin;
    };
  };
}
